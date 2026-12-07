{
  description = "Local server for trevarj.github.io";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.poogo = {
    url = "github:trevarj/poogo";
    flake = false;
  };

  outputs =
    { nixpkgs, poogo, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      poogoHtml = pkgs.writeText "poogo-html.py" ''
        import re
        import sys
        from datetime import datetime
        from html import escape, unescape

        # Match only GitHub's permalink markup and Poogo's generated post rows.
        heading = re.compile(
            r'(<div class="markdown-heading">)<(h[1-6]) class="heading-element">(.*?)</\2>'
            r'<a id="user-content-([^"]*)" class="anchor"[^>]* href="#[^"]*"'
            r'><span aria-hidden="true" class="octicon octicon-link"(?:></span>|/>)</a></div>',
            re.S,
        )
        post_row = r'<tt>([^<]+?) +</tt> (<a href="/posts/[^"]+">.*?</a>)<br>\s*'
        post_list = re.compile(r'<p>((?:' + post_row + r')+|POOGOEMPTYPOSTLIST)</p>')

        def headings(html):
            def heading_id(match):
                wrapper, tag, content, fragment = match.groups()
                slug = escape(unescape(fragment))
                return f'{wrapper}<{tag} class="heading-element" id="{slug}">{content}</{tag}></div>'
            return heading.sub(heading_id, html)

        def posts(match):
            rows = ['<ol class="post-list" role="list">']
            for date, link in re.findall(post_row, match[1]):
                iso_date = datetime.strptime(date, "%d %b %Y").date().isoformat()
                rows.append(f'  <li><time datetime="{iso_date}">{date}</time> {link}</li>')
            return "\n".join([*rows, "</ol>"])

        def page(html, route):
            html = html.replace("<!DOCTYPE html>\n", '<!DOCTYPE html>\n<html lang="en">\n', 1)
            html = html.replace(
                "<body>\n",
                '<body>\n          <a class="skip-link" href="#main-content">Skip to content</a>\n',
                1,
            )
            home_class = ' class="home-index"' if route == "index.html" else ""
            html = html.replace(
                "</header>\n            ",
                f'</header>\n          <main id="main-content" tabindex="-1"{home_class}>\n            ',
                1,
            )
            html = html.replace("\n            <footer>", "\n          </main>\n            <footer>", 1)
            if route in ("index.html", "posts/index.html", "about/index.html"):
                href = f'href="/{route}"'
                html = html.replace(href, f'{href} aria-current="page"', 1)
            if route in ("index.html", "posts/index.html"):
                html = post_list.sub(posts, html, count=1)
            return headings(html)

        if __name__ == "__main__":
            html = sys.stdin.read()
            sys.stdout.write(page(html, sys.argv[1]) if len(sys.argv) > 1 else headings(html))
      '';
      normalizeHtml = "${pkgs.python3}/bin/python3 -X utf8 ${poogoHtml}";
      poogoScript = builtins.replaceStrings
        [
          "source ~/.config/poogo/config.env"
          ''<meta charset=\"UTF-8\">''
          ''restore_raw "$tmpdir/out.html" "$tmpdir" >"$out"''
          ''"$THEME_SWITCHER_TAG" >"$filename.html"''
          ''"//body/*[not(self::header or self::footer)]"''
          "../index.md -nt ../index.html ||"
          ''"$(date -d "@$ts" "+%d %b %Y")"''
          ''done < <(printf "%s\n" "''${ALL_POSTS[@]}" | sort -nr -k1)''
          "md_to_html_page index.md\n"
          ''sed "s;%POSTS%;''${ALL_POSTS[*]:0:6};" index.md >index.md.tmp''
        ]
        [
          "SITE_URL=https://trevs.site\n  GH_TOKEN=\${GH_TOKEN:-}"
          ''<meta charset=\"UTF-8\">
            <meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">''
          ''restore_raw "$tmpdir/out.html" "$tmpdir" | ${normalizeHtml} >"$out"''
          ''
            "$THEME_SWITCHER_TAG" |
                ${normalizeHtml} "$(realpath --relative-to="$(dirname "$HEADER")" "$filename.html")" >"$filename.html"
          ''
          ''"//body/main[@id='main-content']/*"''
          ''
            ../index.md -nt ../index.html ||
                "$HEADER" -nt index.html ||
                "$FOOTER" -nt index.html ||''
          ''"$(LC_ALL=C date -d "@$ts" "+%d %b %Y")"''
          ''done < <(for post in "''${ALL_POSTS[@]}"; do printf "%s\n" "$post"; done | sort -nr -k1)''
          ''
            if [[ ''${#ALL_POSTS[@]} -eq 0 ]]; then
                  ALL_POSTS=(POOGOEMPTYPOSTLIST)
                  printf "%s\n" "''${ALL_POSTS[@]}" >index.md
                fi
                md_to_html_page index.md
          ''
          ''
            sed -e '/^%POSTS%$/r /dev/stdin' -e '/^%POSTS%$/d' index.md >index.md.tmp \
                < <(printf "%s\n" "''${ALL_POSTS[@]:0:6}")''
        ]
        (builtins.readFile "${poogo}/poogo");
      serve = pkgs.writeShellScript "serve-site" ''
        echo "Serving site at http://127.0.0.1:''${PORT:-8000}/"
        exec ${pkgs.python3}/bin/python3 -m http.server "''${PORT:-8000}" --bind 127.0.0.1
      '';
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          curl
          jq
          libxml2
          wget
          python3
          (writeShellScriptBin "poogo" poogoScript)
        ];
      };

      apps.${system}.default = {
        type = "app";
        program = "${serve}";
        meta.description = "Serve the site locally with Python";
      };
    };
}
