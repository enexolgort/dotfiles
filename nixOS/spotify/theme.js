// Injected by Spicetify (nixOS/spotify/package.nix). colors.css links to a
// file theme-apply.sh rewrites; reload the stylesheet when it changes so a
// theme switch recolours a running Spotify.
(function () {
    let last = null;
    async function check() {
        try {
            const css = await (await fetch("colors.css", { cache: "no-store" })).text();
            if (last !== null && css !== last) {
                const link = document.querySelector('link.userCSS[href^="colors.css"]');
                if (link) link.href = "colors.css?" + Date.now();
            }
            last = css;
        } catch (e) {}
    }
    check();
    setInterval(check, 2000);
})();
