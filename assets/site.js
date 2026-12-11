// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA.
// SPDX-License-Identifier: Apache-2.0
//
// Reads the open data the nightly indexer publishes in /data and fills the pages.
// Nothing here connects a wallet or sends anything anywhere.

(function () {
  'use strict';

  var esc = function (s) {
    return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  };
  var n0 = function (n) { return n == null ? '—' : Number(n).toLocaleString('en-US', { maximumFractionDigits: 0 }); };
  var usd = function (n) {
    if (n == null) return '—';
    if (n >= 1e6) return '$' + (n / 1e6).toFixed(1) + 'M';
    if (n >= 1e3) return '$' + (n / 1e3).toFixed(0) + 'k';
    return '$' + n0(n);
  };
  var day = function (iso) {
    try { return new Date(iso).toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' }); } catch (e) { return ''; }
  };
  var safeUrl = function (u) { return /^https:\/\//i.test(u || '') ? u : null; };
  var getJson = function (url) {
    return fetch(url, { cache: 'no-cache' }).then(function (r) {
      if (!r.ok) throw new Error(r.status);
      return r.json();
    });
  };

  // Builder Scoreboard ------------------------------------------------------
  var stageKeys = { 'early-mainnet': 'Early Mainnet', testnet: 'Testnet', idea: 'Idea' };

  function scoreCell(p) {
    if (p.score == null) return '<span class="muted">—</span>';
    return '<span class="scorebar"><i style="width:' + Math.max(0, Math.min(100, p.score)) + '%"></i></span><b>' + p.score + '</b>';
  }

  function rowHtml(p, compact) {
    var site = safeUrl(p.website);
    var name = site ? '<a href="' + esc(site) + '" rel="noopener nofollow" target="_blank">' + esc(p.name) + '</a>' : esc(p.name);
    if (compact) {
      return '<tr><td class="num">' + esc(p.rank) + '</td><td><b>' + name + '</b><div class="small">' + esc(p.category || 'Uncategorised') + '</div></td>' +
        '<td>' + scoreCell(p) + '</td><td class="num">' + n0(p.tx30d) + '</td></tr>';
    }
    return '<tr><td class="num">' + esc(p.rank) + '</td><td><b>' + name + '</b><div class="small">' + esc(p.category || 'Uncategorised') + '</div></td>' +
      '<td>' + scoreCell(p) + '</td><td class="num">' + n0(p.tx30d) + '</td><td class="num">' + usd(p.tvlUsd) + '</td>' +
      '<td class="num">' + esc(p.funded) + ' of ' + esc(p.applied) + '</td></tr>';
  }

  function initScoreboard(root) {
    var compact = root.hasAttribute('data-compact');
    var limit = Number(root.getAttribute('data-limit') || 25);
    var body = root.querySelector('tbody');
    var meta = root.querySelector('[data-meta]');
    var tabs = root.querySelectorAll('[data-stage]');
    var data = null;
    var show = function (key) {
      if (!data) return;
      var stage = stageKeys[key];
      var list = (data.top[stage] || []).slice(0, limit);
      body.innerHTML = list.length ? list.map(function (p) { return rowHtml(p, compact); }).join('') :
        '<tr><td colspan="6" class="muted">No projects in this stage yet.</td></tr>';
      tabs.forEach(function (t) { t.setAttribute('aria-selected', t.getAttribute('data-stage') === key ? 'true' : 'false'); });
      if (meta) {
        meta.textContent = 'Showing the top ' + list.length + ' of ' + n0((data.byStage || {})[stage]) + ' ' + stage +
          ' projects · updated ' + day(data.generatedAt) + ' from public data · scores are drafts, not advice';
      }
    };
    tabs.forEach(function (t) { t.addEventListener('click', function () { show(t.getAttribute('data-stage')); }); });
    getJson('/data/scoreboard/top.json').then(function (d) {
      data = d;
      document.querySelectorAll('[data-total]').forEach(function (total) { total.textContent = n0(Object.values(d.byStage || {}).reduce(function (a, b) { return a + b; }, 0)); });
      show(root.getAttribute('data-start') || 'early-mainnet');
    }).catch(function () {
      body.innerHTML = '<tr><td colspan="6" class="muted">The Scoreboard data could not be loaded right now. It is also on GitHub in data/scoreboard.</td></tr>';
    });
  }

  // Top 5 Index candidate screen -------------------------------------------
  function initCandidates(root) {
    var body = root.querySelector('tbody');
    var meta = root.querySelector('[data-meta]');
    getJson('/data/index.json').then(function (d) {
      var label = { eligible: ['Passes every rule', 'b-green'], pending: ['Being checked', 'b-amber'], fails: ['Fails a rule', 'b-red'] };
      body.innerHTML = (d.platforms || []).map(function (p) {
        var rules = p.rules || {};
        var keys = Object.keys(rules);
        var passed = keys.filter(function (k) { return rules[k] === true; }).length;
        var st = label[p.status] || [p.status, 'b-blue'];
        return '<tr><td><b>' + esc(p.name) + '</b>' + (p.symbol ? ' <span class="small">' + esc(p.symbol) + '</span>' : '') + '</td>' +
          '<td class="num">' + n0(p.tx30d) + '</td><td class="num">' + usd(p.tvlUsd) + '</td>' +
          '<td class="num">' + passed + ' of ' + keys.length + '</td>' +
          '<td><span class="badge ' + st[1] + '">' + esc(st[0]) + '</span></td></tr>';
      }).join('');
      if (meta) {
        var all = (d.platforms || []).length;
        var ok = (d.platforms || []).filter(function (p) { return p.status === 'eligible'; }).length;
        meta.textContent = all + ' platforms screened · ' + ok + ' pass every rule so far · the Index starts once five do · updated ' + day(d.generatedAt) + '.';
      }
    }).catch(function () {
      body.innerHTML = '<tr><td colspan="5" class="muted">The candidate screen could not be loaded right now. It is also on GitHub in data/index.json.</td></tr>';
    });
  }

  // Example countdown on the Proof of Vault preview --------------------------
  function initCountdown(root) {
    var end = Date.now() + Number(root.getAttribute('data-ms') || 0);
    var cells = root.querySelectorAll('b');
    var pad = function (x) { return String(x).padStart(2, '0'); };
    var tick = function () {
      var s = Math.max(0, Math.floor((end - Date.now()) / 1000));
      var v = [Math.floor(s / 86400), pad(Math.floor(s / 3600) % 24), pad(Math.floor(s / 60) % 60), pad(s % 60)];
      cells.forEach(function (c, i) { c.textContent = v[i]; });
    };
    tick();
    setInterval(tick, 1000);
  }

  document.querySelectorAll('[data-scoreboard]').forEach(initScoreboard);
  document.querySelectorAll('[data-candidates]').forEach(initCandidates);
  document.querySelectorAll('[data-countdown]').forEach(initCountdown);
})();
