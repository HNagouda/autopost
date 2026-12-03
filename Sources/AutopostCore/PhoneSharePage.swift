import Foundation

/// The web page the phone loads: the feed and the profile of the preview, drawn in the browser.
public enum PhoneSharePage {
    public static let html = ##"""
    <!doctype html>
    <html lang="en">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover, maximum-scale=1, user-scalable=no">
    <meta name="apple-mobile-web-app-capable" content="yes">
    <meta name="mobile-web-app-capable" content="yes">
    <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
    <meta name="apple-mobile-web-app-title" content="Autopost">
    <meta name="theme-color" content="#ffffff">
    <meta name="referrer" content="no-referrer">
    <title>Autopost</title>
    <style>
    :root { --bg:#fff; --fg:#000; --muted:#737373; --line:#dbdbdb; --chip:#efefef; --accent:#0095f6; color-scheme: light; }
    :root[data-theme="dark"] { --bg:#000; --fg:#f5f5f5; --muted:#a8a8a8; --line:#262626; --chip:#262626; color-scheme: dark; }
    * { box-sizing:border-box; -webkit-tap-highlight-color:transparent; }
    html, body { margin:0; height:100%; background:var(--bg); color:var(--fg); font:14px/1.35 -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif; overscroll-behavior:none; }
    #app { position:fixed; inset:0; display:flex; flex-direction:column; }
    header.top { flex:none; padding:calc(env(safe-area-inset-top) + 6px) 14px 6px; display:flex; align-items:center; justify-content:space-between; min-height:calc(env(safe-area-inset-top) + 46px); }
    header.top h1 { margin:0; font-size:24px; font-weight:700; }
    header.top .icons { display:flex; gap:18px; }
    main { flex:1; overflow-y:auto; -webkit-overflow-scrolling:touch; }
    nav { flex:none; display:flex; justify-content:space-around; padding:8px 0 calc(env(safe-area-inset-bottom) + 8px); border-top:1px solid var(--line); }
    nav button, .icon-btn { background:none; border:0; color:var(--fg); padding:6px 18px; }
    svg { width:24px; height:24px; fill:none; stroke:currentColor; stroke-width:1.8; stroke-linecap:round; stroke-linejoin:round; display:block; }
    svg.fill { fill:currentColor; }
    .post { margin-bottom:18px; }
    .post .head { display:flex; align-items:center; gap:10px; padding:8px 12px; font-weight:600; font-size:13px; }
    .post .head .more { margin-left:auto; }
    .avatar { width:32px; height:32px; border-radius:50%; background:var(--chip); padding:2px; border:2px solid transparent; background-clip:padding-box; box-shadow:0 0 0 2px #e1306c; display:flex; align-items:center; justify-content:center; color:var(--muted); }
    .avatar svg { width:16px; height:16px; }
    .car { position:relative; }
    .strip { display:flex; overflow-x:auto; scroll-snap-type:x mandatory; scrollbar-width:none; -webkit-overflow-scrolling:touch; }
    .strip::-webkit-scrollbar { display:none; }
    .slide { flex:none; width:100%; scroll-snap-align:start; background:var(--chip); position:relative; overflow:hidden; }
    .slide img { width:100%; height:100%; object-fit:cover; display:block; opacity:0; transition:opacity .25s; -webkit-user-drag:none; user-select:none; }
    .slide img.loaded { opacity:1; }
    .counter { position:absolute; top:12px; right:12px; background:rgba(0,0,0,.6); color:#fff; font-size:12px; font-weight:500; padding:3px 9px; border-radius:12px; }
    .pop { position:absolute; inset:0; display:flex; align-items:center; justify-content:center; pointer-events:none; }
    .pop svg { width:90px; height:90px; fill:#fff; stroke:none; filter:drop-shadow(0 2px 8px rgba(0,0,0,.4)); animation:pop .7s ease-out forwards; }
    @keyframes pop { 0% { transform:scale(.3); opacity:0; } 25% { transform:scale(1.1); opacity:1; } 100% { transform:scale(1); opacity:0; } }
    .actions { display:flex; align-items:center; padding:10px 12px 4px; position:relative; }
    .actions .left { display:flex; gap:16px; }
    .actions .right { margin-left:auto; }
    .actions .liked svg { fill:#ff3040; stroke:#ff3040; }
    .dots { position:absolute; left:50%; transform:translateX(-50%); display:flex; gap:4px; }
    .dots i { width:6px; height:6px; border-radius:50%; background:var(--muted); opacity:.4; }
    .dots i.on { background:var(--accent); opacity:1; }
    .caption { padding:0 14px; }
    .caption b { font-weight:600; }
    .caption .time { color:var(--muted); font-size:11px; margin-top:4px; }
    .profile { padding:0 16px 12px; }
    .profile .row { display:flex; align-items:center; justify-content:space-between; padding:6px 0; }
    .profile h2 { margin:0; font-size:22px; font-weight:700; }
    .stats { display:flex; align-items:center; gap:24px; margin:10px 0; }
    .stats .avatar { width:86px; height:86px; }
    .stats .avatar svg { width:40px; height:40px; }
    .stats div.s { text-align:center; } .stats b { display:block; font-size:16px; font-weight:600; }
    .buttons { display:flex; gap:6px; margin-top:10px; }
    .buttons span { flex:1; text-align:center; background:var(--chip); border-radius:8px; padding:7px; font-weight:600; font-size:13px; }
    .tabs { display:flex; border-top:1px solid var(--line); }
    .tabs span { flex:1; display:flex; justify-content:center; padding:10px; color:var(--muted); } .tabs span.on { color:var(--fg); border-bottom:1px solid var(--fg); }
    .grid { display:grid; grid-template-columns:repeat(3, 1fr); gap:2px; }
    .tile { position:relative; aspect-ratio:3/4; background:var(--chip); overflow:hidden; }
    .tile img { width:100%; height:100%; object-fit:cover; display:block; opacity:0; transition:opacity .25s; }
    .tile img.loaded { opacity:1; }
    .tile .badge { position:absolute; top:6px; right:6px; width:16px; height:16px; fill:#fff; stroke:none; filter:drop-shadow(0 1px 2px rgba(0,0,0,.6)); }
    #gear { position:fixed; right:10px; bottom:calc(env(safe-area-inset-bottom) + 64px); z-index:5; background:rgba(120,120,120,.55); color:#fff; border:0; border-radius:50%; width:40px; height:40px; display:flex; align-items:center; justify-content:center; backdrop-filter:blur(8px); -webkit-backdrop-filter:blur(8px); }
    #gear svg { width:20px; height:20px; }
    #level-pill { position:fixed; left:50%; transform:translateX(-50%); top:calc(env(safe-area-inset-top) + 4px); z-index:5; background:rgba(0,0,0,.65); color:#fff; font-size:11px; padding:3px 10px; border-radius:12px; display:none; pointer-events:none; }
    #sheet { position:fixed; inset:0; z-index:10; display:none; background:rgba(0,0,0,.4); }
    #sheet.open { display:block; }
    #sheet .panel { position:absolute; left:0; right:0; bottom:0; background:var(--bg); border-radius:16px 16px 0 0; padding:18px 18px calc(env(safe-area-inset-bottom) + 18px); }
    #sheet h3 { margin:0 0 12px; font-size:16px; }
    #sheet .group { margin-bottom:16px; }
    #sheet label.t { display:block; font-size:12px; color:var(--muted); margin-bottom:6px; }
    .seg { display:flex; background:var(--chip); border-radius:9px; padding:2px; }
    .seg button { flex:1; border:0; background:none; color:var(--fg); padding:8px 0; border-radius:7px; font-size:14px; }
    .seg button.on { background:var(--bg); box-shadow:0 1px 3px rgba(0,0,0,.25); font-weight:600; }
    #sheet .note { font-size:12px; color:var(--muted); margin-top:6px; }
    #banner { position:fixed; left:10px; right:10px; top:calc(env(safe-area-inset-top) + 8px); z-index:8; background:#222; color:#fff; border-radius:12px; padding:10px 12px; font-size:13px; display:none; }
    #banner button { float:right; background:none; border:0; color:#9cf; font-size:13px; }
    #message { position:fixed; inset:0; display:none; align-items:center; justify-content:center; text-align:center; padding:40px; color:var(--muted); background:var(--bg); z-index:20; }
    </style>
    </head>
    <body>
    <div id="app">
      <header class="top" id="top"></header>
      <main id="main"></main>
      <nav>
        <button id="tab-feed" aria-label="Home"></button>
        <button id="tab-profile" aria-label="Profile"></button>
      </nav>
    </div>
    <button id="gear" aria-label="Settings"></button>
    <div id="level-pill"></div>
    <div id="banner"><button id="banner-close">Got it</button>For full screen, tap Share, then Add to Home Screen, and open Autopost from there.</div>
    <div id="sheet"><div class="panel">
      <h3>Preview settings</h3>
      <div class="group"><label class="t">Compression</label><div class="seg" id="seg-level"></div>
        <div class="note">An approximation of Instagram's second JPEG pass. Instagram does not publish its quality.</div></div>
      <div class="group"><label class="t">Appearance</label><div class="seg" id="seg-theme"></div></div>
    </div></div>
    <div id="message"></div>
    <script>
    "use strict";
    const I = {
      home: '<svg viewBox="0 0 24 24"><path d="M3 11l9-8 9 8v10h-6v-6H9v6H3z"/></svg>',
      homeFill: '<svg class="fill" viewBox="0 0 24 24"><path d="M3 11l9-8 9 8v10h-6v-6H9v6H3z"/></svg>',
      user: '<svg viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21c0-4 3.5-6 8-6s8 2 8 6"/></svg>',
      userFill: '<svg class="fill" viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21c0-4 3.5-6 8-6s8 2 8 6z"/></svg>',
      heart: '<svg viewBox="0 0 24 24"><path d="M12 21s-8-5.3-8-11a4.5 4.5 0 018-2.7A4.5 4.5 0 0120 10c0 5.700-8 11-8 11z"/></svg>',
      heartFill: '<svg class="fill" viewBox="0 0 24 24"><path d="M12 21s-8-5.3-8-11a4.5 4.5 0 018-2.7A4.5 4.5 0 0120 10c0 5.700-8 11-8 11z"/></svg>',
      comment: '<svg viewBox="0 0 24 24"><path d="M21 12a8 8 0 01-11.800 7L3 21l2-5.200A8 8 0 1121 12z"/></svg>',
      send: '<svg viewBox="0 0 24 24"><path d="M22 3L2 10l8 3 3 8z"/><path d="M22 3L10 13"/></svg>',
      save: '<svg viewBox="0 0 24 24"><path d="M6 3h12v18l-6-5-6 5z"/></svg>',
      more: '<svg class="fill" viewBox="0 0 24 24"><circle cx="5" cy="12" r="1.600"/><circle cx="12" cy="12" r="1.600"/><circle cx="19" cy="12" r="1.600"/></svg>',
      gear: '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="3"/><path d="M19 12a7 7 0 00-.1-1.200l2-1.500-2-3.400-2.400 1a7 7 0 00-2-1.200L14 3h-4l-.5 2.700a7 7 0 00-2 1.200l-2.400-1-2 3.400 2 1.500A7 7 0 005 12c0 .4 0 .8.100 1.200l-2 1.500 2 3.400 2.400-1a7 7 0 002 1.200L10 21h4l.5-2.700a7 7 0 002-1.200l2.400 1 2-3.400-2-1.500c.1-.4.100-.8.100-1.200z"/></svg>',
      carousel: '<svg class="badge" viewBox="0 0 24 24"><path d="M8 3h13v13H8zM3 8h3v13h13v-3H5V8z"/></svg>',
      grid: '<svg viewBox="0 0 24 24"><path d="M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z"/></svg>',
      reels: '<svg viewBox="0 0 24 24"><rect x="3" y="4" width="18" height="16" rx="3"/><path d="M10 9l5 3-5 3z"/></svg>',
      tagged: '<svg viewBox="0 0 24 24"><rect x="4" y="4" width="16" height="16" rx="2"/><circle cx="12" cy="10" r="2.500"/><path d="M7 19c1-3 3-4 5-4s4 1 5 4"/></svg>',
      chev: '<svg viewBox="0 0 24 24" style="width:14px;height:14px"><path d="M6 9l6 6 6-6"/></svg>',
    };
    const $ = (id) => document.getElementById(id);
    const store = { get(k, d) { try { return localStorage.getItem(k) ?? d; } catch (e) { return d; } }, set(k, v) { try { localStorage.setItem(k, v); } catch (e) {} } };
    let state = null, tab = store.get("tab", "feed"), level = store.get("level", "off"), theme = store.get("theme", "auto"), liked = {};

    function applyTheme() {
      const dark = theme === "dark" || (theme === "auto" && matchMedia("(prefers-color-scheme: dark)").matches);
      document.documentElement.dataset.theme = dark ? "dark" : "light";
      document.querySelector('meta[name="theme-color"]').content = dark ? "#000000" : "#ffffff";
    }
    function img(src, cls) { return '<img ' + (cls ? 'class="' + cls + '" ' : '') + 'alt="" draggable="false" onload="this.classList.add(\'loaded\')" src="' + src + '">'; }
    function url(p, i) { return "slide/" + p + "/" + i + "?level=" + level + "&v=" + state.version; }
    function esc(t) { return String(t).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]); }

    function renderChrome() {
      $("tab-feed").innerHTML = tab === "feed" ? I.homeFill : I.home;
      $("tab-profile").innerHTML = tab === "profile" ? I.userFill : I.user;
      $("gear").innerHTML = I.gear;
      $("top").innerHTML = tab === "feed"
        ? '<h1>Home</h1><div class="icons">' + I.heart + I.send + '</div>'
        : '<h2 style="margin:0;font-size:22px;font-weight:700;display:flex;align-items:center;gap:6px">' + esc(state.handle) + I.chev + '</h2><div class="icons">' + I.more + '</div>';
      const pill = $("level-pill");
      pill.style.display = level === "off" ? "none" : "block";
      pill.textContent = "Compressed · " + (level === "light" ? "Light" : "Heavy");
    }

    function renderFeed() {
      const posts = state.feed.map((p) => {
        const info = state.posts[p];
        const slides = Array.from({ length: info.slides }, (_, i) =>
          '<div class="slide" style="aspect-ratio:' + info.ratio + '">' + img(url(p, i)) + '</div>').join("");
        const dots = info.slides > 1 ? '<div class="dots">' + Array.from({ length: info.slides }, (_, i) => '<i class="' + (i === 0 ? "on" : "") + '"></i>').join("") + '</div>' : "";
        return '<article class="post" data-post="' + p + '">' +
          '<div class="head"><div class="avatar">' + I.user + '</div>' + esc(state.handle) + '<span class="more">' + I.more + '</span></div>' +
          '<div class="car"><div class="strip" data-slides="' + info.slides + '">' + slides + '</div>' +
          (info.slides > 1 ? '<div class="counter">1/' + info.slides + '</div>' : "") + '</div>' +
          '<div class="actions"><div class="left like-btn">' + (liked[p] ? '<span class="liked">' + I.heartFill + '</span>' : I.heart) + I.comment + I.send + '</div>' + dots + '<div class="right">' + I.save + '</div></div>' +
          '<div class="caption"><div><b>Liked by a friend and others</b></div><div><b>' + esc(state.handle) + '</b>&nbsp; ' + esc(info.name) + '</div><div class="time">Just now</div></div></article>';
      }).join("");
      $("main").innerHTML = posts;
      document.querySelectorAll(".strip").forEach((strip) => {
        const post = strip.closest(".post");
        const counter = post.querySelector(".counter"), dots = post.querySelectorAll(".dots i");
        strip.addEventListener("scroll", () => {
          const i = Math.round(strip.scrollLeft / strip.clientWidth);
          if (counter) counter.textContent = (i + 1) + "/" + strip.dataset.slides;
          dots.forEach((d, n) => d.classList.toggle("on", n === i));
        }, { passive: true });
        let last = 0;
        strip.addEventListener("touchend", () => {
          const now = Date.now();
          if (now - last < 300) {
            const p = post.dataset.post; liked[p] = true;
            const pop = document.createElement("div"); pop.className = "pop"; pop.innerHTML = I.heartFill;
            strip.parentElement.appendChild(pop); setTimeout(() => pop.remove(), 750);
            post.querySelector(".like-btn").firstElementChild.outerHTML = '<span class="liked">' + I.heartFill + '</span>';
          }
          last = now;
        });
      });
      post_scroll();
    }
    let focusPost = null;
    function post_scroll() {
      if (focusPost === null) return;
      const el = document.querySelector('.post[data-post="' + focusPost + '"]');
      if (el) $("main").scrollTop = el.offsetTop - 4;
      focusPost = null;
    }

    function renderProfile() {
      const tiles = state.profile.map((p) => {
        const info = state.posts[p];
        return '<div class="tile" data-post="' + p + '">' + img(url(p, 0)) + (info.slides > 1 ? I.carousel : "") + '</div>';
      }).join("");
      $("main").innerHTML = '<div class="profile"><div class="stats"><div class="avatar">' + I.user + '</div>' +
        '<div class="s"><b>' + state.posts.length + '</b>posts</div><div class="s"><b>1,204</b>followers</div><div class="s"><b>388</b>following</div></div>' +
        '<div>Photos on film and digital</div><div class="buttons"><span>Edit profile</span><span>Share profile</span></div></div>' +
        '<div class="tabs"><span class="on">' + I.grid + '</span><span>' + I.reels + '</span><span>' + I.tagged + '</span></div><div class="grid">' + tiles + '</div>';
      document.querySelectorAll(".tile").forEach((t) => t.addEventListener("click", () => { focusPost = t.dataset.post; setTab("feed"); }));
    }

    function render() {
      applyTheme(); renderChrome();
      const keep = $("main").scrollTop;
      if (tab === "feed") renderFeed(); else renderProfile();
      if (focusPost === null) $("main").scrollTop = keep;
      renderSheet();
    }
    function setTab(t) { tab = t; store.set("tab", t); $("main").scrollTop = 0; render(); }
    $("tab-feed").onclick = () => setTab("feed");
    $("tab-profile").onclick = () => setTab("profile");

    function seg(id, options, current, onPick) {
      const el = $(id);
      el.innerHTML = options.map((o) => '<button data-v="' + o[0] + '" class="' + (o[0] === current ? "on" : "") + '">' + o[1] + '</button>').join("");
      el.querySelectorAll("button").forEach((b) => b.onclick = () => onPick(b.dataset.v));
    }
    function renderSheet() {
      seg("seg-level", [["off", "None"], ["light", "Light"], ["heavy", "Heavy"]], level, (v) => { level = v; store.set("level", v); render(); });
      seg("seg-theme", [["auto", "Auto"], ["light", "Light"], ["dark", "Dark"]], theme, (v) => { theme = v; store.set("theme", v); render(); });
    }
    $("gear").onclick = () => $("sheet").classList.add("open");
    $("sheet").onclick = (e) => { if (e.target === $("sheet")) $("sheet").classList.remove("open"); };
    matchMedia("(prefers-color-scheme: dark)").addEventListener("change", applyTheme);
    if (!navigator.standalone && store.get("banner", "") !== "x") {
      $("banner").style.display = "block";
      $("banner-close").onclick = () => { $("banner").style.display = "none"; store.set("banner", "x"); };
    }

    async function load() {
      try {
        const r = await fetch("state.json", { cache: "no-store" });
        if (!r.ok) throw new Error(r.status);
        const next = await r.json();
        $("message").style.display = "none";
        const changed = !state || state.version !== next.version || state.handle !== next.handle || JSON.stringify(state.feed) !== JSON.stringify(next.feed);
        state = next;
        if (changed) render();
      } catch (e) {
        $("message").style.display = "flex";
        $("message").textContent = "Autopost is not answering. It may have been closed, the Mac may be asleep, or the phone left the Wi-Fi. Open Autopost, press the QR button in the preview and scan the new code.";
      }
    }
    load(); setInterval(load, 3000);
    </script>
    </body>
    </html>
    """##
}
