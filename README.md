# Linear pong Business Cards

This is a business card I designed for myself. It plays either 1 or 2 player "linear pong" game. Players need to hit the "ball" (the lit LED) when it is in the 4 positions closest to the end. On each hit, the game speeds up. 

If the player misses, there's a cooldown before they can try and hit the ball again. You will only get 1 chance to time your hit correctly, so don't mash the button!

In 1 player mode, player 2 always hits the ball. So it's a battle of endurance to see how long you can last.

# Weird Hacks & Kludges

The game was written in AVR assembly in a normal text editor, then I ran simulations and made updates until it worked correctly. It probably has a couple of suboptimal bits but works quite well!

It contains a bit-banged TM1640 driver which may be useful to someone out there.

The power supply is a bit weird. It's a little out of spec (very slightly past the recommended voltage for the Attiny10), the inline diode drops the voltage to something reasonable. This was cheaper than finding a suitable regulator (a Zener would work fine too but I didn't have the right one handy). It will work with only a single CR2032 cell, but it's less bright, so you'll have to modify the boards and the TM1640 driver to increase the brightness to compensate. I find it works a bit better with the 2x CR2032 batteries.

# Actually Making this

You'll need the board production files to make the boards (there's in their own folder), but I included the full KiCAD files if you want to make changes.

This project is very cheap to build. The parts cost maybe USD 2, the main cost is the board except at unusual scale. I've included a BOM in the top level directory, although it's just exported from KiCAD.

If you want to make your own version of this for yourself, go ahead! I only ask that you don't claim to have written the code, and share the source code with anyone who wants to learn. Also please send me a photo! I would love to see the results.
