#!/usr/bin/env bash
# =============================================================================
# Astrea - provd Yealink : installe (ou retire) les blocs Astrea dans les
# templates personnalisés des plugins provd wazo-yealink-* (méthode officielle
# Wazo : var/templates/). Les blocs lisent les options provd de l'appareil
# écrites par « Astrea Admin Tools » :
#   - base.tpl (postes)      : touches ligne + étiquettes (BLF Manager),
#                              affichage adaptatif des contacts, écran non réveillé par les BLF, paramètres
#                              Phone Manager (astrea_params) ;
#   - base-dect.tpl (bases)  : paramètres Phone Manager (astrea_params).
#
#   sudo bash astrea-provd.sh --dry-run          # montre, n'écrit rien
#   sudo bash astrea-provd.sh                    # installe / met à jour
#   sudo bash astrea-provd.sh --plugin wazo-yealink-v87
#   sudo bash astrea-provd.sh --remove           # retire les blocs (purge)
#   sudo bash astrea-provd.sh --no-regen         # n'appelle pas la régénération
#   sudo bash astrea-provd.sh --regen-all        # régénère aussi si rien n'a changé
#
# - Contrôle avant écriture : les blocs sont rendus par Jinja (Python de la
#   stack) avec un appareil fictif ; en cas d'erreur, rien n'est écrit.
# - Idempotent : tout ancien bloc Astrea (v1 à v6) est remplacé.
# - Sauvegarde horodatée de chaque fichier modifié (<fichier>.astrea-AAAAMMJJ-HHMMSS).
# - Sans template personnalisé, copie d'abord celui du plugin (doc Wazo).
# - Régénère ensuite les fichiers des appareils des plugins modifiés (API
#   provd officielle POST /pg_mgr/reload, clé de service wazo-provd-cli de la
#   stack, réservée à root) ; les appareils les prennent à leur prochaine
#   synchronisation ou à leur prochain provisionnement.
# - Les blocs sont embarqués en base64 (le dépôt public n'accepte pas la
#   syntaxe Jinja en clair).
# =============================================================================
set -euo pipefail

BLOCK_VERSION="v6"
PLUGINS_DIR="/var/lib/wazo-provd/plugins"
BASE_B64="eyMtIEFzdHJlYSB2NiA6IHRvdWNoZXMgbGlnbmUgKyDDqXRpcXVldHRlcyAoYXN0cmVhX2xpbmVrZXlzIC8gYXN0cmVhX2xpbmVsYWJlbHMpLCBhZmZpY2hhZ2UgYWRhcHRhdGlmLCDDqWNyYW4gbm9uIHLDqXZlaWxsw6kgcGFyIGxlcyBCTEYsIHBhcmFtw6h0cmVzIFBob25lIE1hbmFnZXIgKGFzdHJlYV9wYXJhbXMpIC0jfQp7JSBzZXQgYXN0cmVhX29wdCA9IFhYX29wdGlvbnMuZ2V0KCdhc3RyZWFfbGluZWtleXMnLCAxKSAtJX0KeyUgc2V0IGFzdHJlYV9tYXAgPSBhc3RyZWFfb3B0IGlmIGFzdHJlYV9vcHQgaXMgbWFwcGluZyBlbHNlIHsnMSc6IGFzdHJlYV9vcHR9IC0lfQp7JSBzZXQgYXN0cmVhX2xiID0gWFhfb3B0aW9ucy5nZXQoJ2FzdHJlYV9saW5lbGFiZWxzJykgLSV9CnslIHNldCBhc3RyZWFfbGIgPSBhc3RyZWFfbGIgaWYgYXN0cmVhX2xiIGlzIG1hcHBpbmcgZWxzZSB7fSAtJX0KeyUgc2V0IGFzdHJlYV9tYXggPSAoKGFzdHJlYV9tYXAudmFsdWVzKCl8bWFwKCdpbnQnKXxsaXN0KSArIFsxXSl8bWF4IC0lfQpmZWF0dXJlcy5hdXRvX2xpbmVrZXlzLmVuYWJsZSA9IDAKeyUgZm9yIGFzdHJlYV9ubywgYXN0cmVhX2xpbmUgaW4gWFhfc2lwX2xpbmVzfGRpY3Rzb3J0IGlmIGFzdHJlYV9saW5lIC0lfQphY2NvdW50Lnt7IGFzdHJlYV9ubyB9fS5udW1iZXJfb2ZfbGluZWtleSA9IDEKYWNjb3VudC57eyBhc3RyZWFfbm8gfX0uYXV0b19sYWJlbC5lbmFibGUgPSAwCnslIGVuZGZvciAtJX0KeyUgaWYgYXN0cmVhX21heCA+IDEgb3IgYXN0cmVhX2xiIC0lfQp7JSBzZXQgYXN0cmVhID0gbmFtZXNwYWNlKHBvcz0xKSAtJX0KeyUgZm9yIGFzdHJlYV9ubywgYXN0cmVhX2xpbmUgaW4gWFhfc2lwX2xpbmVzfGRpY3Rzb3J0IGlmIGFzdHJlYV9saW5lIC0lfQp7JSBzZXQgYXN0cmVhX251bSA9IGFzdHJlYV9saW5lLmdldCgnbnVtYmVyJykgb3IgJycgLSV9CnslIHNldCBhc3RyZWFfdHBsID0gKGFzdHJlYV9sYi5nZXQoYXN0cmVhX25vKSBvciAnJyl8c3RyaW5nfHJlcGxhY2UoJ1xyJywgJyAnKXxyZXBsYWNlKCdcbicsICcgJyl8cmVwbGFjZSgnJU5VTEwlJywgJycpfHRydW5jYXRlKDIwLCBUcnVlLCAnJykgLSV9CnslIGZvciBpIGluIHJhbmdlKGFzdHJlYV9tYXAuZ2V0KGFzdHJlYV9ubywgMSl8aW50KSAtJX0KbGluZWtleS57eyBhc3RyZWEucG9zIH19LnR5cGUgPSAxNQpsaW5la2V5Lnt7IGFzdHJlYS5wb3MgfX0ubGluZSA9IHt7IGFzdHJlYV9ubyB9fQpsaW5la2V5Lnt7IGFzdHJlYS5wb3MgfX0udmFsdWUgPSB7eyBhc3RyZWFfbnVtIH19CmxpbmVrZXkue3sgYXN0cmVhLnBvcyB9fS5sYWJlbCA9IHt7IGFzdHJlYV90cGx8cmVwbGFjZSgne259JywgbG9vcC5pbmRleHxzdHJpbmcpfHJlcGxhY2UoJ3tudW19JywgYXN0cmVhX251bSkgaWYgYXN0cmVhX3RwbCBlbHNlIGFzdHJlYV9udW0gfX0KeyUgc2V0IGFzdHJlYS5wb3MgPSBhc3RyZWEucG9zICsgMSAtJX0KeyUgZW5kZm9yIC0lfQp7JSBlbmRmb3IgLSV9CnslIGVuZGlmIC0lfQpwaG9uZV9zZXR0aW5nLmNvbnRhY3RfcGhvdG9fZGlzcGxheS5lbmFibGUgPSAyCmZlYXR1cmVzLmJsZl9hY3RpdmVfYmFja2xpZ2h0LmVuYWJsZSA9IDAKeyMgUGFyYW3DqHRyZXMgQXN0cmVhIChQaG9uZSBNYW5hZ2VyKSA6IG9wdGlvbiBwcm92ZCBhc3RyZWFfcGFyYW1zID0geyAiY2zDqS55ZWFsaW5rIjogInZhbGV1ciIgfS4KICAgIMOJY3JpdHMgZW4gZGVybmllciA6IGlscyBsJ2VtcG9ydGVudCBzdXIgY2UgcXVpIHByw6ljw6hkZS4gQ2zDqXMgbGltaXTDqWVzIMOgIGxldHRyZXMsIGNoaWZmcmVzLCDCqyAuIMK7IGV0IMKrIF8gwrsgOyB2YWxldXJzIHN1ciB1bmUgbGlnbmUuICN9CnslIHNldCBhc3RyZWFfcCA9IFhYX29wdGlvbnMuZ2V0KCdhc3RyZWFfcGFyYW1zJykgLSV9CnslIGlmIGFzdHJlYV9wIGlzIG1hcHBpbmcgLSV9CnslIGZvciBhc3RyZWFfaywgYXN0cmVhX3YgaW4gYXN0cmVhX3B8ZGljdHNvcnQgLSV9CnslIGlmIGFzdHJlYV9rIGlzIHN0cmluZyBhbmQgYXN0cmVhX3YgaXMgbm90IG5vbmUgYW5kIChhc3RyZWFfa3xyZXBsYWNlKCcuJywgJycpfHJlcGxhY2UoJ18nLCAnJykpLmlzYWxudW0oKSAtJX0Ke3sgYXN0cmVhX2sgfX0gPSB7eyBhc3RyZWFfdnxzdHJpbmd8cmVwbGFjZSgnXHInLCAnICcpfHJlcGxhY2UoJ1xuJywgJyAnKSB9fQp7JSBlbmRpZiAtJX0KeyUgZW5kZm9yIC0lfQp7JSBlbmRpZiAtJX0K"
DECT_B64="eyMtIEFzdHJlYSB2NiAoREVDVCkgOiBwYXJhbcOodHJlcyBQaG9uZSBNYW5hZ2VyIChvcHRpb24gcHJvdmQgYXN0cmVhX3BhcmFtcyksIGFqb3V0w6lzIGVuIGZpbiBkZSBiYXNlLWRlY3QudHBsIC0jfQp7IyBQYXJhbcOodHJlcyBBc3RyZWEgKFBob25lIE1hbmFnZXIpIDogb3B0aW9uIHByb3ZkIGFzdHJlYV9wYXJhbXMgPSB7ICJjbMOpLnllYWxpbmsiOiAidmFsZXVyIiB9LgogICAgw4ljcml0cyBlbiBkZXJuaWVyIDogaWxzIGwnZW1wb3J0ZW50IHN1ciBjZSBxdWkgcHLDqWPDqGRlLiBDbMOpcyBsaW1pdMOpZXMgw6AgbGV0dHJlcywgY2hpZmZyZXMsIMKrIC4gwrsgZXQgwqsgXyDCuyA7IHZhbGV1cnMgc3VyIHVuZSBsaWduZS4gI30KeyUgc2V0IGFzdHJlYV9wID0gWFhfb3B0aW9ucy5nZXQoJ2FzdHJlYV9wYXJhbXMnKSAtJX0KeyUgaWYgYXN0cmVhX3AgaXMgbWFwcGluZyAtJX0KeyUgZm9yIGFzdHJlYV9rLCBhc3RyZWFfdiBpbiBhc3RyZWFfcHxkaWN0c29ydCAtJX0KeyUgaWYgYXN0cmVhX2sgaXMgc3RyaW5nIGFuZCBhc3RyZWFfdiBpcyBub3Qgbm9uZSBhbmQgKGFzdHJlYV9rfHJlcGxhY2UoJy4nLCAnJyl8cmVwbGFjZSgnXycsICcnKSkuaXNhbG51bSgpIC0lfQp7eyBhc3RyZWFfayB9fSA9IHt7IGFzdHJlYV92fHN0cmluZ3xyZXBsYWNlKCdccicsICcgJyl8cmVwbGFjZSgnXG4nLCAnICcpIH19CnslIGVuZGlmIC0lfQp7JSBlbmRmb3IgLSV9CnslIGVuZGlmIC0lfQo="

# Régénération (vérifié dans le code Wazo, 15/12/2026) :
#  - wazo-provd app.py pg_reload : recharge le plugin et reconfigure TOUS ses
#    appareils (tous tenants), c'est-à-dire régénère leurs fichiers ;
#  - REST : POST <provd>/pg_mgr/reload {"id": <plugin>}, ACL
#    provd.pg_mgr.reload.create ;
#  - wazo-auth-keys config.yml : wazo-provd-cli, system_user root, ACL provd.#,
#    clé /var/lib/wazo-auth-keys/wazo-provd-cli-key.yml (service_id / service_key).
# Adresses locales, modifiables par l'environnement. provd sert son API sous /0.2/
# (main.py : root_resource.putChild(API_VERSION, ...)) ; /provd/ n'existe que derrière nginx.
# wazo-auth 127.0.0.1:9497/0.1 vérifié sur steven-seagull le 15/12/2026 (token obtenu).
KEY_FILE="${ASTREA_KEY_FILE:-/var/lib/wazo-auth-keys/wazo-provd-cli-key.yml}"
AUTH_URL="${ASTREA_AUTH_URL:-http://127.0.0.1:9497/0.1}"
PROVD_URL="${ASTREA_PROVD_URL:-http://127.0.0.1:8666/0.2}"

DRY=0; REMOVE=0; ONLY=""; REGEN=1
usage() { sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'; }
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1 ;;
    --remove) REMOVE=1 ;;
    --plugin) ONLY="${2:-}"; shift ;;
    --no-regen) REGEN=0 ;;
    --regen-all) REGEN=2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Option inconnue : $1 (voir --help)" >&2; exit 2 ;;
  esac
  shift
done

[ "$(id -u)" -eq 0 ] || { echo "À lancer en root : sudo bash $0" >&2; exit 1; }
command -v base64 >/dev/null && command -v awk >/dev/null || { echo "base64 et awk sont requis" >&2; exit 1; }

# Début d'un bloc Astrea (toutes versions) et bloc de fin de base.tpl.
MARK_RE='^[{]#- Astrea'
MSP_RE='^[{]%[ ]*block model_specific_parameters'

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
printf '%s' "$BASE_B64" | base64 -d > "$TMP/base.blk"
printf '%s' "$DECT_B64" | base64 -d > "$TMP/dect.blk"
grep -q "Astrea $BLOCK_VERSION" "$TMP/base.blk" && grep -q "Astrea $BLOCK_VERSION" "$TMP/dect.blk" || { echo "Blocs embarqués invalides" >&2; exit 1; }

# Contrôle de rendu Jinja avec le Python de provd (ou celui du système).
if [ "$REMOVE" -eq 0 ]; then
  PY=""
  for c in /opt/venvs/wazo-provd/bin/python3 /usr/bin/python3; do
    if [ -x "$c" ] && "$c" -c 'import jinja2' 2>/dev/null; then PY="$c"; break; fi
  done
  if [ -z "$PY" ]; then
    echo "ATTENTION : Python avec jinja2 introuvable, contrôle de rendu impossible." >&2
    [ "$DRY" -eq 1 ] || { echo "Abandon par sécurité (relancer avec --dry-run pour voir les changements)." >&2; exit 1; }
  else
    "$PY" - "$TMP/base.blk" "$TMP/dect.blk" > "$TMP/render.txt" <<'PYEOF' || { echo "ERREUR : rendu Jinja des blocs Astrea en échec, rien n'est écrit." >&2; cat "$TMP/render.txt" >&2; exit 1; }
import sys, jinja2
env = jinja2.Environment()
lines = {'1': {'number': '8001'}, '2': {'number': '8002'}}
opts = {
    'astrea_linekeys': {'1': 3, '2': 2},
    'astrea_linelabels': {'1': 'Ligne {n}'},
    'astrea_params': {'voice.vad': '1', 'static.network.vlan.internet_port_vid': '7', 'bad key!': 'x'},
}
for path in sys.argv[1:]:
    out = env.from_string(open(path, encoding='utf-8').read()).render(XX_options=opts, XX_sip_lines=lines)
    assert 'voice.vad = 1' in out, path
    assert 'bad key' not in out, path
    if 'base.blk' in path:
        assert 'linekey.5.line = 2' in out, out
        assert 'linekey.2.label = Ligne 2' in out, out
    out_empty = env.from_string(open(path, encoding='utf-8').read()).render(XX_options={}, XX_sip_lines=lines)
    print('--- ' + path + ' ---')
    print(out)
print('RENDU OK')
PYEOF
    echo "Contrôle de rendu Jinja : OK ($PY)"
  fi
fi

shopt -s nullglob
plugins=( "$PLUGINS_DIR"/wazo-yealink-* )
[ ${#plugins[@]} -gt 0 ] || { echo "Aucun plugin wazo-yealink-* dans $PLUGINS_DIR"; exit 0; }

STAMP="$(date +%Y%m%d-%H%M%S)"
changed=0
regen=()  # plugins dont un template a changé

# process <plugin_dir> <template> <bloc> <mode : before-msp | append>
process() {
  local p="$1" tpl="$2" blk="$3" mode="$4" name src custom
  name="$(basename "$p")"
  [ -f "$p/templates/$tpl" ] || return 0
  custom="$p/var/templates/$tpl"
  if [ -f "$custom" ]; then src="$custom"
  elif [ "$REMOVE" -eq 1 ]; then echo "• $name/$tpl : pas de template personnalisé, rien à retirer"; return 0
  else src="$p/templates/$tpl"; echo "• $name/$tpl : pas de template personnalisé, copie de l'original du plugin"
  fi
  if [ "$mode" = before-msp ]; then
    grep -qE "$MSP_RE" "$src" || { echo "• $name/$tpl : bloc model_specific_parameters introuvable, ignoré"; return 0; }
    # Retire tout bloc Astrea (du marqueur jusqu'au bloc de fin), réinsère le nouveau.
    awk -v blk="$blk" -v remove="$REMOVE" -v mre="$MARK_RE" -v bre="$MSP_RE" '
      BEGIN { while ((getline l < blk) > 0) b = b l "\n" }
      $0 ~ mre { skip = 1 }
      $0 ~ bre { skip = 0; if (remove != 1) printf "%s", b }
      !skip { print }
    ' "$src" > "$TMP/new.tpl"
  else
    # Bloc en fin de fichier : retire tout bloc Astrea (marqueur → fin), puis ajoute.
    awk -v blk="$blk" -v remove="$REMOVE" -v mre="$MARK_RE" '
      BEGIN { while ((getline l < blk) > 0) b = b l "\n" }
      $0 ~ mre { skip = 1 }
      !skip { print }
      END { if (remove != 1) printf "%s", b }
    ' "$src" > "$TMP/new.tpl"
  fi

  if [ -f "$custom" ] && cmp -s "$custom" "$TMP/new.tpl"; then
    echo "• $name/$tpl : déjà à jour ($( [ "$REMOVE" -eq 1 ] && echo 'aucun bloc Astrea' || echo "bloc $BLOCK_VERSION" ))"
    return 0
  fi
  [ "$(head -n 1 "$src")" = "$(head -n 1 "$TMP/new.tpl")" ] || { echo "• $name/$tpl : 1re ligne modifiée, abandon par sécurité" >&2; return 0; }

  echo "• $name/$tpl : $( [ "$REMOVE" -eq 1 ] && echo 'retrait du bloc Astrea' || echo "installation du bloc $BLOCK_VERSION" )"
  if [ "$DRY" -eq 1 ]; then
    diff -u "$src" "$TMP/new.tpl" | sed 's/^/    /' | head -n 80 || true
    return 0
  fi
  mkdir -p "$p/var/templates"
  [ -f "$custom" ] && cp -p "$custom" "$custom.astrea-$STAMP" && echo "    sauvegarde : $custom.astrea-$STAMP"
  cp "$TMP/new.tpl" "$custom"; chmod 644 "$custom"
  if [ "$REMOVE" -eq 1 ]; then grep -q "Astrea" "$custom" && echo "    ATTENTION : un bloc Astrea subsiste" >&2
  else grep -q "Astrea $BLOCK_VERSION" "$custom" || echo "    ATTENTION : bloc non trouvé après écriture" >&2
  fi
  changed=$((changed + 1))
  [[ " ${regen[*]-} " == *" $name "* ]] || regen+=("$name")
}

# Régénère les fichiers des appareils des plugins modifiés. En cas d'échec,
# les templates restent écrits : on donne la marche à suivre à la main.
regenerate() {
  local id key resp tok name ok=0
  command -v curl >/dev/null || { echo "  curl introuvable." >&2; return 1; }
  [ -r "$KEY_FILE" ] || { echo "  Clé de service introuvable : $KEY_FILE" >&2; return 1; }
  id="$(sed -n 's/^service_id:[[:space:]]*//p' "$KEY_FILE" | tr -d "\"'\r")"
  key="$(sed -n 's/^service_key:[[:space:]]*//p' "$KEY_FILE" | tr -d "\"'\r")"
  [ -n "$id" ] && [ -n "$key" ] || { echo "  Clé de service illisible : $KEY_FILE" >&2; return 1; }
  # Clé et token passés à curl par l'entrée standard (-K -) : jamais visibles dans ps.
  resp="$(printf 'user = "%s:%s"\n' "$id" "$key" | curl -fsS -K - -H 'Content-Type: application/json' -d '{"expiration": 600}' "$AUTH_URL/token")" || { echo "  Token refusé par wazo-auth ($AUTH_URL)." >&2; return 1; }
  tok="$(printf '%s' "$resp" | tr -d '\n' | sed -n 's/.*"token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
  [ -n "$tok" ] || { echo "  Réponse de wazo-auth sans token." >&2; return 1; }
  for name in "${regen[@]}"; do
    echo "• $name : régénération des fichiers de tous ses appareils…"
    if printf 'header = "X-Auth-Token: %s"\n' "$tok" | curl -fsS -K - -X POST -H 'Content-Type: application/vnd.proformatique.provd+json' \
         -d "{\"id\": \"$name\"}" "$PROVD_URL/pg_mgr/reload" >/dev/null; then
      echo "    OK"; ok=$((ok + 1))
    else echo "    ÉCHEC (provd $PROVD_URL)" >&2
    fi
  done
  printf 'url = "%s/token/%s"\n' "$AUTH_URL" "$tok" | curl -fsS -K - -X DELETE >/dev/null 2>&1 || true  # révoque le token
  [ "$ok" -eq "${#regen[@]}" ]
}

for p in "${plugins[@]}"; do
  [ -n "$ONLY" ] && [ "$(basename "$p")" != "$ONLY" ] && continue
  process "$p" base.tpl "$TMP/base.blk" before-msp
  process "$p" base-dect.tpl "$TMP/dect.blk" append
done

# --regen-all : tous les plugins traités, même sans changement de template.
if [ "$REGEN" -eq 2 ] && [ "$DRY" -eq 0 ]; then
  regen=()
  for p in "${plugins[@]}"; do
    [ -n "$ONLY" ] && [ "$(basename "$p")" != "$ONLY" ] && continue
    regen+=("$(basename "$p")")
  done
fi

echo
if [ "$DRY" -eq 1 ]; then echo "Mode --dry-run : rien n'a été écrit."
elif [ "$changed" -gt 0 ] || [ "$REGEN" -eq 2 ]; then
  echo "$changed template(s) modifié(s)."
  regen_ok=0
  if [ "$REGEN" -ge 1 ] && [ ${#regen[@]} -gt 0 ]; then
    echo "Régénération des fichiers des appareils (${regen[*]}) :"
    regenerate && regen_ok=1
  fi
  echo
  echo "Étapes suivantes :"
  if [ "$regen_ok" -eq 1 ]; then
    echo "  1. Fichiers régénérés. Les appareils les prennent à leur prochaine"
    echo "     synchronisation (portail ou Astrea Admin Tools) ou au prochain provisionnement."
  else
    echo "  1. Régénérer les appareils : relancer ce script sans --no-regen, enregistrer dans"
    echo "     « Astrea Admin Tools », ou reconfigure + synchronize des appareils concernés."
  fi
  echo "  2. Contrôler un appareil : head -n 1 <plugin>/var/tftpboot/<mac>.cfg  (doit commencer par #!version)"
  echo "  3. Annuler : remettre la sauvegarde <template>.astrea-$STAMP puis relancer la régénération."
else echo "Rien à modifier. Pour régénérer quand même les fichiers des appareils : --regen-all"
fi
