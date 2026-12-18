@echo off
set "EDGE=C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
set "OUT=C:\Users\43779\Desktop\board-game-app\docs\05-design\logo"
"%EDGE%" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=1024,1024 --screenshot="%OUT%\dice-buddy.png" "file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/logo/dice-buddy.html"
"%EDGE%" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=1024,1024 --screenshot="%OUT%\t-up.png" "file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/logo/t-up.html"
"%EDGE%" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=1024,1024 --screenshot="%OUT%\pawn-pal.png" "file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/logo/pawn-pal.html"
"%EDGE%" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=1024,1024 --screenshot="%OUT%\card-die.png" "file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/logo/card-die.html"
"%EDGE%" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --default-background-color=00000000 --window-size=1024,1024 --screenshot="%OUT%\card-die-circle.png" "file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/logo/card-die-circle.html"
"%EDGE%" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=1720,1000 --screenshot="%OUT%\sheet.png" "file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/logo/sheet.html"
