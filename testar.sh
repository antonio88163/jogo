set -x
mkdir -p build/telas
adb install build/teste.apk
adb shell settings put secure immersive_mode_confirmations confirmed
adb logcat -c
# o celular virtual desenha tudo no processador e acusa "não responde": clica em Esperar
esperar_se_travou() { for i in 1 2 3; do adb shell dumpsys window | grep -q "Application Not Responding" || return 0; echo travou >> build/telas/travou.txt; adb shell input tap 1200 698; sleep 20; done; }
adb shell monkey -p br.antonio.sobrevivencia -c android.intent.category.LAUNCHER 1
sleep 45
esperar_se_travou
adb exec-out screencap -p > build/telas/menu.png
adb shell pidof br.antonio.sobrevivencia > build/telas/pid.txt || true
adb shell input tap 1200 549
sleep 8
esperar_se_travou
adb exec-out screencap -p > build/telas/criar.png
adb shell pidof br.antonio.sobrevivencia > build/telas/pid2.txt || true
adb shell input tap 1200 513
sleep 60
esperar_se_travou
adb exec-out screencap -p > build/telas/jogando.png
adb shell pidof br.antonio.sobrevivencia > build/telas/pid3.txt || true
adb logcat -d -s godot:* AndroidRuntime:E > build/telas/log.txt
adb logcat -d -b crash > build/telas/crash.txt || true
adb logcat -d | grep -iE "sobrevivencia|lowmemory|lmkd|fatal|signal 1|ANR in" | tail -150 > build/telas/sistema.txt || true
