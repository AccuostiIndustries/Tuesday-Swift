//
//  Tokenizer.swift
//  Tuesday
//
//  Created by Accuosti Industries on 7/6/26.
//

import Foundation
import SwiftUI

@available(iOS 16.0, *)
@available(macOS 13.0, *)

public class Tuesday {
    
    public var merges: [Pair:Int] = [:]
    public var vocab: [Int:Data] = [:]
    public var specials: [Int:String] = [:]
    
    var pattern = /'(?i:[sdmt]|ll|ve|re)|[^\r\n\p{L}\p{N}]?+\p{L}++|\p{N}{1,3}+| ?[^\s\p{L}\p{N}]++[\r\n]*+|\s++$|\s*[\r\n]|\s+(?!\S)|\s/
    var tokenizerStateFile: String
        
    public struct Pair: Hashable {
        let a: Int
        let b: Int
    }
    
    struct State: Codable {
        var merges: [[Int]] = []
        var vocab: [Int:[Int]] = [:]
        var specials: [Int:String] = [:]
    }
    
    /// Initialize Tuesday by calling tokenizer = Tuesday(tokenizerStateFile: "your-json-here.json")
    public init(tokenizerStateFile: String) {
        self.tokenizerStateFile = tokenizerStateFile
        loadState()
    }
    
    /// Simply returns the UTF-8 encoded input text
    public func getEncoding(text: String) -> [Int] {
        var encodedText = [Int]()
        
        for enc in text.utf8 {
            encodedText.append(Int(enc))
        }
        
        return encodedText
    }
    
    /// Splits text at their special tokens. Special tokens are defined by <|thisIsASpecial|> by default, but you can pass in your own expression.
    public func splitOnSpecials(text: String, pattern: Regex<Substring> = /<\|.*?\|>|[^<]+/) -> [String] {
        var splitText: [String] = []

        let _: [()] = text.matches(of: pattern).map {
            splitText.append(String(text[$0.range]))
        }
        
        return splitText
    }
    
    /// This function accepts a String, splits it into an array of String, encodes each position in the array, and returns an array containing each encoded array.
    /// (Simplified) Ie.  "Tuesday is a great tokenizer" -> ["Tuesday", "is", "a", "great", "tokenizer"] -> [[1, 2, 3, 4], [5], [6], [7, 8], [9, 10, 11]]
    public func encodeChunk(text: String) -> [[Int]] {
        var encodedChunk: [[Int]] = []
        
        /// Split text using Tuesday's split pattern
        let splitText = text.matches(of: pattern).map(\.output)
        
        for split in splitText {
            let encoding = getEncoding(text: String(split))
            encodedChunk.append(encoding)
        }
            
        return encodedChunk
    }
    
    /// Merges the given pair and returns the new array replacing equivalent successive encoding positions and pairs with newID. This does not mutate encodings, but produces a new array entirely.
    /// Ie. Let's say encodings = [1, 2, 1, 2, 3, 2], pair = (a: 1, b: 2), and newID = 4
    /// We perform the merges where applicable and expect the resulting array to be [4, 4, 3, 2]
    func mergePair(encodings: [Int], pair: Pair, newID: Int) -> [Int] {
        var merged: [Int] = []
        
        var i = 0
        for _ in encodings {
            if i < encodings.count {
                /// Here, we access each value in the pair via dot notation as opposed to something like Pair[0] - but it's just as easy.
                if i < encodings.count - 1 && pair.a == encodings[i] && pair.b == encodings[i + 1] {
                    merged.append(newID)
                    i += 2
                } else {
                    merged.append(Int(encodings[i]))
                    i += 1
                }
            }
        }
        
        return merged
    }
    
    /// Converts a String to an array of token IDs using the provided merge rules and special tokens.
    /// Merges uses Pair, which acts as a tuple of tokenIDs, where each position can be accessed in a way similar to Dict.
    /// Ie. (a: 12, b: 345) where the first tokenID is 12 (represented by a) and the second tokenID is 345 (represented by b).
    public func encode(text: String, merges: [Pair:Int], specials: [Int:String]) -> [Int] {
        var encodings: [Int] = []
        var segments: [String] = []
        var specialLookup: [String:Int] = [:]
                
        if specials.isEmpty {
            segments = [text]
        } else {
            segments = splitOnSpecials(text: text)
        }
        
        if specials.isEmpty {
            specialLookup = [:]
        } else {
            for (key, value) in specials {
                specialLookup[value] = key
            }
        }
        
        for segment in segments {
            if specialLookup[segment] != nil {
                encodings.append(specialLookup[segment]!)
                continue
            }
            
            var chunks = encodeChunk(text: segment)
            for (pair,newID) in merges.sorted(by: { $0.value < $1.value }) {
                var chunked: [[Int]] = []
                
                for chunk in chunks {
                    let p = Pair(a: pair.a, b: pair.b)
                    chunked.append(mergePair(encodings: chunk, pair: p, newID: newID))
                }
                
                chunks = chunked
            }
            
            for chunk in chunks {
                for token in chunk {
                    encodings.append(Int(token))
                }
            }
        }
        
        return encodings
    }
    
    /// Converts token IDs to their corresponding tokens. Vocab uses type Data for UInt8 -> String conversion.
    public func decode(ids: [Int], vocab: [Int:Data], specials: [Int:String]) -> String {
        var bytes: [UInt8] = []
                
        for id in ids {
            if let special = specials[id] {
                bytes.append(contentsOf: special.utf8)
            } else if let token = vocab[id] {
                bytes.append(contentsOf: token)
            } else {
                fatalError("Invalid token: \(id)")
            }
        }
        
        let data = Data(bytes)
        let string = String(data: data, encoding: .utf8)
                        
        guard let decoded = string else {
            /// IMPORTANT: If this print statement fires (potentially many times), it does NOT necessarily mean that your data is bad.
            /// This happens due to the handling of "broken" UTF-8. During BPE encoding, your vocabulary will almost certainly contain merges that split a "UTF-8" encoding in half, resulting in an incomplete sequence that cannot be displayed in UI.
            /// This is normal as long as your model predictions meet your expectations (well, how well it's trained is up to you!). In that case your vocabulary is fine :)
            print("Invalid UTF-8")
            print(bytes.map { String(format: "%02X", $0) }.joined(separator: " "))
            return ""
        }
        
        return decoded
    }
    
    /// Tuesday calls this function automatically upon initialization to load the provided state (JSON).
    func loadState() {
        let decoder = JSONDecoder()
        
        if let url = Bundle.main.url(forResource: tokenizerStateFile, withExtension: "json"), let data = try? Data(contentsOf: url) {
            do {
                let decoded = try decoder.decode(State.self, from: data)
                
                for merge in decoded.merges {
                    let pair = Pair(a: merge[0], b: merge[1])
                    let newID = merge[2]
                    merges[pair] = newID
                }
                
                for (key, bytes) in decoded.vocab {
                    if let k = Int(exactly: key) {
                        let byteArray: [UInt8] = bytes.map { UInt8(clamping: $0) }
                        vocab[k] = Data(byteArray)
                    }
                }
                
                specials = decoded.specials
                
                /// This is very helpful for debugging performance problems. Ideally, you should see this print one time. If the debugger is full of "Loaded State" messages, ones that originate from Tuesday and nowhere else, the performance of your app will be degraded as it is constantly loading your JSON.
                /// I recommend either establishing a ModelService class that handles the tokenizer or alternatively initializing Tuesday one time and having it passed through views.
                print("Loaded State")
            } catch {
                print("Failed to decode: \(String(describing: error))")
            }
        }
    }
}

