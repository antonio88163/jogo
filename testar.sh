set -x
mkdir -p build/telas
adb install build/teste.apk
adb shell settings put secure immersive_mode_confirmations confirmed
adb logcat -c
adb shell monkey -p br.antonio.sobrevivencia -c android.intent.category.LAUNCHER 1
sleep 45
adb exec-out screencap -p > build/telas/menu.png
adb shell pidof br.antonio.sobrevivencia > build/telas/pid.txt || true
adb shell input tap 1200 549
sleep 8
adb shell input tap 1200 513
sleep 60
adb exec-out screencap -p > build/telas/jogando.png
adb logcat -d -s godot:* AndroidRuntime:E > build/telas/log.txt
