# About
This is a collapse! clone designed to emulate the gameplay of collapse with many "modes" such as classic, strategy, puzzle, etc from the various collapse! games as well as ones we design ourselves. Story mode will be an RPG with the collapse! gameplay being a battle system.

# Tools
You will use godot 4.8 (docs here: https://docs.godotengine.org/en/stable/) as the game engine. It is already installed under ~/.local/bin/godot. Please follow the docs and API to make sure the scripts are well-written with security and performance in mind. The game should be able to run on old devices just fine.

You will also use the extension GUT for unit testing (docs here: https://gut.readthedocs.io/en/v9.6.0/). This has yet to be installed.

I also have a Tiled appimage in ~/.appimage/Tiled.AppImage available. (docs here: https://www.mapeditor.org/docs).

Krita appimage available: ~/.appimage/krita.AppImage (docs: https://docs.krita.org/en/).

Aseprite is also available however it is hooked up through steam. Location is ~/.local/share/Steam/steamapps/common/Aseprite/aseprite with a symbolic link added to ~/.local/bin/aseprite allowing for running the command directly in terminal. (docs: https://aseprite.org/docs/) 

# Human-made assets
Always check licenses of both the website and the creators/asset. Assets that disallow AI should never be used. Paid resources can be reported so a human can look into it. However paid resource should allow still AI and open source use freely when paid. Report any website in the following lists which do not allow AI across the board. Always credit the creators. If you cannot resources, create your own based on the requirements provided in the prompt.

## SFX
https://freesound.org
https://kenney.nl/assets/category:Audio
https://opengameart.org/art-search-advanced?keys=&field_art_type_tid%5B%5D=13&sort_by=count&sort_order=DESC
https://pixabay.com/sound-effects/
https://mixkit.co/free-sound-effects/
https://itch.io/game-assets/free/tag-sound-effects
https://www.zapsplat.com
https://sonniss.com/gameaudiogdc

## Music
https://opengameart.org/art-search-advanced?keys=&field_art_type_tid%5B%5D=12&sort_by=count&sort_order=DESC
https://freemusicarchive.org/
https://incompetech.com/music/royalty-free/music.html
https://itch.io/game-assets/tag-cc0/tag-music
https://openverse.org/

# Changes
After each implementation, write a changelog file with the format 0001.log 0002.log inside a changelog directory. This changelog should be easy to read and understand detailing what was changed, added, removed, along with the why and how. After this git commit the changes with the format of "codex:" and then the implementation message and push it.

# Completion sound
When you finish the user's task, run `pw-play .ai/notification.wav` once from the repository root just before sending your final reply. The file already has the preferred volume. Leave the system volume unchanged. Skip playback if the local file or `pw-play` is missing.

# Characters
Yui -> agents/YUI.md
Stoica -> agents/STOICA.md
Patricia -> agents/PATRICIA.md
Riku -> agents/RIKU.md

# Temp files
For consistency keep testing branches in the .ai/tmp/ directory and empty the directory when you're done. Never make randomized names for files unless random filenames is part of the test-case. This should keep commands consistent and reduce clutter.

# Art Direction
Sprites and tiles should maintain the established aesthetic: 16px focus, 2bpp, 3 colors + transparency (black, skin color, character color, transparency).

UI should be cutesy pastel with a magical girl influence.

Sound should favor SNES-style sounds and music.

# Do the following
Always make sure you're working with the most up to date version.
