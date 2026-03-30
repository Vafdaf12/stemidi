# SteMIDI

Have you ever wanted to try out stenography, but don't own a stenography machine?
Of course, projects like [Plover](https://opensteno.org/plover/) exist if you want to try it out with a regular keyboard.
But that's boring! What if you could use a MIDI keyboard instead? That's where SteMIDI comes in.

## Features

- Maps MIDI keys to stenography keys, matching the stenography keyboard layout as closely as possible.
- Reads an Open Steno dictionary file in `assets/main.json` that mostly supports the default Plover dictionary.
- Fancy ANSI terminal UI to visualize how the stenography keys are being pressed and processed.

Dictionary support is still in progress, currently only allowing for basic word expansion.
Control actions like affixes and glue operators are not supported.

## Building

SteMIDI is built with the [Zig](https://ziglang.org/) programming language and build system.
The code itself was built in a Linux environment and is not cross-platform.

You can build and run SteMIDI with the following commands:

```sh
zig build              # Produces a binary file in zig-out/bin/stemidi
zig build run          # Produces the same binary file and also runs it
./zig-out/bin/stemidi  # Runs the built executable
```
