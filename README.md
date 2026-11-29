# Tuesday
Tuesday. Coming in Swift.

**Tuesday is designed around performance, simplicity, and adaptability.**
With the Swift release of Tuesday, you can now take advantage of all of its benefits in your Xcode projects while forgetting it's even there. 

'''
Looking for Tuesday in [Python](https://github.com/AccuostiIndustries/Tuesday)?
'''

### Installation
Simply add a new package dependency in your desired Xcode project and paste the following link into the search field.
>https://github.com/AccuostiIndustries/Tuesday-Swift
### Usage
Tuesday can be imported into your project file and initialized in just two simple lines of code.

```swift
import Tuesday

tokenizer = Tuesday(tokenizerStateFile: "your_file.json")
```

Using Tuesday is just as simple. 

```swift
inputText = "Tuesday is great!"

encoded = tokenizer.encode(inputText, tokenizer.merges, tokenizer.specials) // Returns [84, 11046, 338, 750, 33]

decoded = tokenizer.decode(encoded, tokenizer.vocab, tokenizer.specials)

print(decoded) // Prints "Tuesday is great!"
```

### Customization
Tuesday is flexible and allows developers to bring their own vocabularies and use them seamlessly. In order to achieve this, Tuesday accepts the following JSON format.

```json
{
    "merges":
    [
        [32, 97, 256],
        [29, 42, 257],
        ...
    ],
    
    "specials": 
    
}
```


