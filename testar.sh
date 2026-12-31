set -x
mkdir -p build/telas
# abre o jogo sem tela no próprio computador; com erro de script, não publica
timeout 120 "$RUNNER_TEMP/godot" --headless --path jogo --quit-after 900 > build/telas/godot.txt 2>&1 || echo "saiu com codigo $?" >> build/telas/godot.txt
# entra no lobby, abre a mochila e espera a partida começar
timeout 150 "$RUNNER_TEMP/godot" --headless --path jogo --quit-after 2400 -- --lobby >> build/telas/godot.txt 2>&1 || echo "lobby saiu com codigo $?" >> build/telas/godot.txt
if grep -q "SCRIPT ERROR" build/telas/godot.txt; then cat build/telas/godot.txt; exit 1; fi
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
adb shell input tap 2090 966
sleep 45
esperar_se_travou
adb exec-out screencap -p > build/telas/aviao.png
adb shell input tap 2138 833
sleep 60
esperar_se_travou
adb exec-out screencap -p > build/telas/jogando.png
adb shell pidof br.antonio.sobrevivencia > build/telas/pid3.txt || true
adb logcat -d -s godot:* AndroidRuntime:E > build/telas/log.txt
adb logcat -d | tail -6000 > build/telas/tudo.txt || true
adb logcat -d -b crash > build/telas/crash.txt || true
adb logcat -d | grep -iE "sobrevivencia|lowmemory|lmkd|fatal|signal 1|ANR in" | tail -150 > build/telas/sistema.txt || true
