#!/usr/bin/env bash
# One-time signing setup for spol81/my. Never send the key or password to chat.
set -euo pipefail
umask 077
repo=spol81/my
keydir="$HOME/.winter-clock-signing"
key="$keydir/winter-clock.p12"
alias_name=winter-clock

for cmd in gh keytool base64 sha256sum; do
  command -v "$cmd" >/dev/null || { echo "Не установлен $cmd. Выполни: pkg install gh openjdk-17 coreutils"; exit 1; }
done
mkdir -p "$keydir"
chmod 700 "$keydir"

if ! gh auth status --hostname github.com >/dev/null 2>&1; then
  echo "Войди в GitHub по показанному одноразовому коду на странице github.com/login/device."
  gh auth login --hostname github.com --git-protocol https --web
fi
[[ "$(gh api user --jq .login)" == "spol81" ]] || {
  echo "Выполни вход именно в аккаунт spol81. Ничего не изменено."; exit 1;
}
names="$(gh secret list --repo "$repo" --json name --jq '.[].name')"
vars="$(gh variable list --repo "$repo" --json name,value --jq '.[] | select(.name == "ANDROID_SIGNING_CERT_SHA256") | .value')"

if [[ ! -f "$key" && ( -n "$vars" || "$names" =~ ANDROID_KEYSTORE_(B64|PASSWORD) ) ]]; then
  echo "Подпись уже настроена или настройка началась. Не создавай второй ключ. Восстанови резервную копию."; exit 1
fi
if [[ -z "$vars" && "$names" =~ ANDROID_KEYSTORE_(B64|PASSWORD) ]]; then
  echo "Найдены существующие секреты, но нет отпечатка. Останавливаюсь, чтобы не заменить ключ."; exit 1
fi

if [[ -f "$key" ]]; then
  echo "Использую существующий ключ $key"
  read -rsp 'Введи его пароль (не отображается): ' ANDROID_KEYSTORE_PASSWORD; echo
else
  echo "Придумай длинный уникальный пароль, сохрани его в менеджере паролей."
  read -rsp 'Пароль (не отображается): ' ANDROID_KEYSTORE_PASSWORD; echo
  read -rsp 'Повтори пароль: ' confirm; echo
  [[ "$ANDROID_KEYSTORE_PASSWORD" == "$confirm" && ${#ANDROID_KEYSTORE_PASSWORD} -ge 16 ]] || { echo "Пароли не совпадают или короче 16 символов."; exit 1; }
  unset confirm
fi
export ANDROID_KEYSTORE_PASSWORD
trap 'unset ANDROID_KEYSTORE_PASSWORD' EXIT

if [[ ! -f "$key" ]]; then
  keytool -genkeypair -storetype PKCS12 -keystore "$key" -alias "$alias_name" \
    -keyalg RSA -keysize 3072 -validity 18263 -dname "CN=Winter Clock" \
    -storepass:env ANDROID_KEYSTORE_PASSWORD -keypass:env ANDROID_KEYSTORE_PASSWORD
  chmod 600 "$key"
fi
fingerprint="$(keytool -exportcert -storetype PKCS12 -keystore "$key" -alias "$alias_name" \
  -storepass:env ANDROID_KEYSTORE_PASSWORD | sha256sum | cut -d' ' -f1)"
[[ "$fingerprint" =~ ^[0-9a-f]{64}$ ]]
if [[ -n "$vars" && "$vars" != "$fingerprint" ]]; then
  echo "Отпечаток не совпадает. Существующую подпись не меняю."; exit 1
fi

gh variable set ANDROID_SIGNING_CERT_SHA256 --repo "$repo" --body "$fingerprint"
base64 -w0 "$key" | gh secret set ANDROID_KEYSTORE_B64 --repo "$repo"
printf '%s' "$ANDROID_KEYSTORE_PASSWORD" | gh secret set ANDROID_KEYSTORE_PASSWORD --repo "$repo"

unset ANDROID_KEYSTORE_PASSWORD
echo "Готово: постоянная подпись сохранена в GitHub."
echo "Отпечаток (не секрет): $fingerprint"
echo "Резервная копия: $key"
echo "Не удаляй Termux, пока не сделаешь резервную копию зашифрованного файла в защищённом месте."
echo "Пароль и ключ никому не отправляй."
