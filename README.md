# Linear pong Business Cards

This is a business card I designed for myself. It plays either 1 or 2 player "linear pong" game. Players need to hit the "ball" (the lit LED) when it is in the 4 positions closest to the end. On each hit, the game speeds up. 

If the player misses, there's a cooldown before they can try and hit the ball again. You will only get 1 chance to time your hit correctly, so don't mash the button!

In 1 player mode, player 2 always hits the ball. So it's a battle of endurance to see how long you can last.

# Weird Hacks & Kludges

The game was written in AVR assembly in a normal text editor, then I ran simulations and made updates until it worked correctly. It probably has a couple of suboptimal bits but works quite well! I enjoy coding AVR assembly so no part of this was automated. Every line of imperfect code was 100% produced by meat, as a gift from me to you. It should be possible to optimize or change the behavior with AI though, I left a ton of comments in the code, in case that's what you want to do!

It contains a bit-banged TM1640 driver which may be useful to someone out there.

The power supply is a bit weird. It's a little out of spec (very slightly past the recommended voltage for the Attiny10), the inline diode drops the voltage to something reasonable. This was cheaper than finding a suitable regulator (a Zener would work fine too but I didn't have the right one handy). It will work with only a single CR2032 cell, but it's less bright, so you'll have to modify the boards and the TM1640 driver to increase the brightness to compensate. I find it works a bit better with the 2x CR2032 batteries.

# Actually Making this

You'll need the board production files to make the boards (they're in their own folder), but I included the full KiCAD files if you want to make changes.

This project is very cheap to build. The parts cost maybe USD 2, the main cost is the board except at unusual scale. I've included a BOM in the top level directory, although it's just exported from KiCAD.

If you want to make your own version of this for yourself, go ahead! I only ask that you don't claim to have written the code, and share the source code with anyone who wants to learn. Also please send me a photo! I would love to see the results.

# Image

![A photo of the business card that plays pong](https://raw.githubusercontent.com/seanboyce/linear-pong-card/main/pongcard.jpg)

# Why?

Here in Asia, people mostly just take photos of business cards rather than hand them out anyway. So why not do something fun? Also I really wanted an excuse to make a game for the Attiny10.

(Actually I made another game too! But I don't feel like sharing it yet.)
