#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

rm -rf -- public
mkdir -p public/_errors
cp assets/style.css public/
if [[ -d games ]]; then
    cp -R games public/
fi
html_args=()
if [[ -f assets/enhance.js ]]; then
    cp assets/enhance.js public/
    html_args=(--variable=enhance:true)
fi

pages=(content/*.md)
printf '# yath\n\n> Personal site of yath.\n\n## Pages\n\n' > public/llms.txt
for source in "${pages[@]}" content/_errors/404.md; do
    page=${source#content/}
    page=${page%.md}
    output=public/$page
    metadata=$(pandoc -f markdown -t plain --wrap=none --template=/dev/stdin "$source" <<'TEMPLATE'
$title$
$summary$
TEMPLATE
    )
    title=${metadata%%$'\n'*}
    summary=${metadata#*$'\n'}

    pandoc -f markdown -t html --template=assets/page.html "${html_args[@]}" "$source" -o "$output.html"
    {
        printf '# %s\n\n' "$title"
        pandoc -f markdown -t commonmark --wrap=none "$source"
    } > "$output.md"
    {
        printf '=== yath ===\n\n%s\n\n' "$title"
        pandoc -f markdown -t plain --columns=80 "$source"
        printf '\nPages:\n'
        for other in "${pages[@]}"; do
            [[ $other != "$source" ]] || continue
            other=${other#content/}
            printf '  /%s.txt\n' "${other%.md}"
        done
        printf '  /llms.txt\n'
    } > "$output.txt"

    if [[ $page != _errors/* ]]; then
        printf -- '- [%s](/%s.md): %s\n' "$title" "$page" "$summary" >> public/llms.txt
    fi
done
