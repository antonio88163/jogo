#!/usr/bin/env bash
# Uso: publicar.sh VERSION_CODE  (roda no GitHub Actions)
set -euo pipefail
code=$1
v=4.5.1-stable
base=https://github.com/godotengine/godot/releases/download/$v
cd "$RUNNER_TEMP"
curl -sSLfo g.zip $base/Godot_v${v}_linux.x86_64.zip && unzip -q g.zip && mv Godot_v${v}_linux.x86_64 godot
curl -sSLfo t.tpz $base/Godot_v${v}_export_templates.tpz
modelos="$HOME/.local/share/godot/export_templates/4.5.1.stable"
mkdir -p "$modelos" "$HOME/.config/godot"
unzip -q -j -o t.tpz templates/android_release.apk templates/android_debug.apk -d "$modelos"
keytool -genkeypair -keystore debug.keystore -storepass android -keypass android -alias androiddebugkey \
  -keyalg RSA -keysize 2048 -validity 100 -dname CN=debug
cat > "$HOME/.config/godot/editor_settings-4.5.tres" <<FIM
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
export/android/debug_keystore = "$RUNNER_TEMP/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
FIM
# chave de assinatura: a do dono (segredos) ou uma temporária de teste
if [ -n "${KEYSTORE_B64:-}" ]; then
  echo "$KEYSTORE_B64" | base64 -d > chave.jks
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER=livevoz GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEYSTORE_PASSWORD"
else
  echo "::warning::Sem os segredos de assinatura: usando chave de teste guardada no cache"
  mkdir -p "$HOME/chave-teste"
  [ -f "$HOME/chave-teste/teste.jks" ] || cp debug.keystore "$HOME/chave-teste/teste.jks"
  cp "$HOME/chave-teste/teste.jks" chave.jks
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
fi
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$RUNNER_TEMP/chave.jks"
cd "$GITHUB_WORKSPACE/jogo"
sed -i "s/^const CODIGO := .*/const CODIGO := $code/" versao.gd
sed -i "s/^version\/code=.*/version\/code=$code/; s/^version\/name=.*/version\/name=\"0.$code\"/" export_presets.cfg
mkdir -p ../build
"$RUNNER_TEMP/godot" --headless --import
"$RUNNER_TEMP/godot" --headless --export-release Android ../build/Sobrevivencia.apk
test -s ../build/Sobrevivencia.apk
# cópia só para o celular virtual de teste
sed -i 's/^architectures\/x86_64=false/architectures\/x86_64=true/' export_presets.cfg
"$RUNNER_TEMP/godot" --headless --export-release Android ../build/teste.apk
printf '{"versionCode":%s,"url":"https://github.com/%s/releases/latest/download/Sobrevivencia.apk"}\n' "$code" "$GITHUB_REPOSITORY" > ../build/version.json
