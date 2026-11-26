/* KD Teams · Koma Development · https://komadev.dk */
(() => {
    const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'kd_teams';
    const $ = (s) => document.querySelector(s);
    const el = (tag, cls, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; return e; };
    const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

    let L = {};
    let state = { team: null, me: 0, invites: [], colors: [], byId: true, max: 4, hud: true };
    let pickedColor = null;

    const t = (k, ...a) => { let s = L[k] || k; a.forEach((v) => { s = s.replace(/%s/, v); }); return s; };

    const post = (name, data = {}) => fetch(`https://${RES}/${name}`, {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data),
    }).then((r) => r.json()).catch(() => null);

    const ICON = {
        crown: '<svg viewBox="0 0 24 24"><path d="M3 18h18l-2-11-5 4-2-6-2 6-5-4z"/></svg>',
        kick: '<svg viewBox="0 0 24 24"><path d="M18 6 6 18M6 6l12 12"/></svg>',
        promote: '<svg viewBox="0 0 24 24"><path d="m12 19V5M5 12l7-7 7 7"/></svg>',
    };

    function applyLocale() {
        document.querySelectorAll('[data-l]').forEach((e) => { e.textContent = t(e.dataset.l); });
        document.querySelectorAll('[data-ph]').forEach((e) => { e.placeholder = t(e.dataset.ph); });
    }

    function setAccent(color) {
        document.documentElement.style.setProperty('--accent', color || '#4f8cff');
    }

    // ─── Panel ─────────────────────────────────────────────────────────────
    function render() {
        const team = state.team;
        $('#view-none').classList.toggle('hidden', !!team);
        $('#view-team').classList.toggle('hidden', !team);
        renderInvites();
        if (!team) {
            setAccent(null);
            $('#teamName').textContent = t('title');
            $('#teamSub').textContent = t('no_team');
            return;
        }
        setAccent(team.color);
        const isLeader = team.leader === state.me;
        $('#teamName').textContent = team.name;
        $('#teamSub').textContent = `${team.members.length}/${team.max} · ${t('leader')}: ${(team.members.find((m) => m.leader) || {}).name || '-'}`;
        $('#memberCount').textContent = `${team.members.length}/${team.max}`;
        const act = $('#activity');
        act.classList.toggle('hidden', !team.activity);
        act.textContent = team.activity || '';

        const ul = $('#members');
        ul.innerHTML = '';
        team.members.forEach((m) => {
            const li = el('li', 'member');
            const initials = m.name.split(' ').map((p) => p[0]).join('').slice(0, 2).toUpperCase();
            const ready = team.readyCheck ? (m.ready === true ? 'yes' : m.ready === false ? 'no' : '') : '';
            li.innerHTML = `
                <div class="avatar">${esc(initials)}${m.leader ? `<span class="crown">${ICON.crown}</span>` : ''}</div>
                <div class="m-info">
                    <div class="m-name">${esc(m.name)} ${m.id === state.me ? `<small>(${t('you')})</small>` : ''}</div>
                    <div class="m-meta">${team.readyCheck ? `<span class="ready ${ready}"></span>` : ''}${m.leader ? t('leader') : '#' + m.id}</div>
                </div>`;
            if (isLeader && m.id !== state.me) {
                const acts = el('div', 'm-act');
                const pr = el('button', '', ICON.promote); pr.title = t('promote');
                pr.onclick = () => act2('promote', { target: m.id });
                const kk = el('button', 'kick', ICON.kick); kk.title = t('kick');
                kk.onclick = () => act2('kick', { target: m.id });
                acts.append(pr, kk);
                li.append(acts);
            }
            ul.append(li);
        });
        for (let i = team.members.length; i < team.max; i++) {
            ul.append(el('li', 'member free', esc(t('free_slot'))));
        }

        $('#leaderActions').classList.toggle('hidden', !isLeader);
        $('#disbandBtn').classList.toggle('hidden', !isLeader);
        $('#inviteBtn').disabled = team.members.length >= team.max || team.locked;
        $('#inviteBtn').style.opacity = $('#inviteBtn').disabled ? 0.5 : 1;
        $('#hudToggle').checked = state.hud;
    }

    function renderInvites() {
        const wrap = $('#inviteList');
        wrap.innerHTML = '';
        if (state.team || !state.invites.length) return;
        const h = el('label', 'lbl', esc(t('invites')));
        wrap.append(h);
        state.invites.forEach((inv) => {
            const c = el('div', 'invite-card');
            c.innerHTML = `<span class="dot" style="background:${esc(inv.color)};box-shadow:0 0 10px ${esc(inv.color)}"></span>
                <div class="m-info"><div class="m-name">${esc(inv.teamName)}</div><div class="m-meta">${esc(inv.from)}</div></div>`;
            const b = el('div', 'btns');
            const a = el('button', 'btn sm primary', esc(t('accept')));
            a.onclick = () => act2('accept', { teamId: inv.teamId });
            const d = el('button', 'btn sm ghost', esc(t('decline')));
            d.onclick = () => act2('decline', { teamId: inv.teamId });
            b.append(a, d);
            c.append(b);
            wrap.append(c);
        });
    }

    async function act2(name, data) {
        const res = await post('action', { name, data });
        if (res && res.team !== undefined) {
            state.team = res.team || null;
            render();
        }
        return res;
    }

    async function loadNearby() {
        const ul = $('#nearby');
        ul.innerHTML = '';
        const list = (await post('nearby')) || [];
        if (!list.length) { ul.append(el('li', 'none', esc(t('nearby_empty')))); return; }
        list.forEach((p) => {
            const li = el('li');
            li.innerHTML = `<span>${esc(p.name)}<small>#${p.id}</small></span>`;
            const b = el('button', 'btn sm primary', esc(t('invite')));
            if (p.inTeam) { b.disabled = true; b.style.opacity = 0.4; }
            b.onclick = async () => { b.disabled = true; await act2('invite', { target: p.id }); };
            li.append(b);
            ul.append(li);
        });
    }

    function openSheet(id) {
        ['#inviteSheet', '#renameSheet'].forEach((s) => { if (s !== id) $(s).classList.add('hidden'); });
        $(id).classList.toggle('hidden');
    }

    $('#closeBtn').onclick = () => post('close');
    $('#createBtn').onclick = () => act2('create', { name: $('#createName').value });
    $('#createName').addEventListener('keydown', (e) => { if (e.key === 'Enter') $('#createBtn').click(); });
    $('#inviteBtn').onclick = () => { openSheet('#inviteSheet'); if (!$('#inviteSheet').classList.contains('hidden')) loadNearby(); };
    $('#byIdBtn').onclick = async () => {
        const id = parseInt($('#byId').value, 10);
        if (!id) return;
        const res = await act2('invite', { target: id, byId: true });
        if (res && res.ok) $('#byId').value = '';
    };
    $('#readyBtn').onclick = () => act2('readycheck');
    $('#renameBtn').onclick = () => {
        openSheet('#renameSheet');
        $('#renameInput').value = state.team ? state.team.name : '';
        pickedColor = state.team ? state.team.color : null;
        const sw = $('#swatches');
        sw.innerHTML = '';
        state.colors.forEach((c) => {
            const s = el('button', 'swatch' + (c === pickedColor ? ' on' : ''));
            s.style.background = c;
            s.onclick = () => { pickedColor = c; sw.querySelectorAll('.swatch').forEach((x) => x.classList.remove('on')); s.classList.add('on'); };
            sw.append(s);
        });
    };
    $('#renameCancel').onclick = () => $('#renameSheet').classList.add('hidden');
    $('#renameSave').onclick = async () => {
        const res = await act2('rename', { name: $('#renameInput').value, color: pickedColor });
        if (res && res.ok) $('#renameSheet').classList.add('hidden');
    };
    $('#leaveBtn').onclick = () => act2('leave');
    let disbandArmed = 0;
    $('#disbandBtn').onclick = () => {
        if (Date.now() - disbandArmed < 3000) { act2('disband'); disbandArmed = 0; $('#disbandBtn').textContent = t('disband'); return; }
        disbandArmed = Date.now();
        $('#disbandBtn').textContent = t('confirm_disband');
        setTimeout(() => { $('#disbandBtn').textContent = t('disband'); }, 3000);
    };
    $('#hudToggle').onchange = (e) => { state.hud = e.target.checked; post('hud', { enabled: state.hud }); };

    document.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && !$('#panel').classList.contains('hidden')) post('close');
    });

    // ─── Toasts ────────────────────────────────────────────────────────────
    const toastsByTeam = {};
    function toast(text, type = 'info', opts = {}) {
        const n = el('div', `toast ${type}`);
        n.innerHTML = `<div class="t-h">${esc(opts.title || t('brand'))}</div><div>${esc(text)}</div>`;
        if (opts.hint) n.append(el('div', 't-hint', esc(opts.hint)));
        const life = (opts.timeout || 4.5) * 1000;
        if (opts.timeout) {
            const bar = el('div', 'bar', '<i></i>');
            n.append(bar);
            bar.firstChild.animate([{ transform: 'scaleX(1)' }, { transform: 'scaleX(0)' }], { duration: life, fill: 'forwards' });
        }
        $('#stack').append(n);
        const kill = () => { if (!n.isConnected) return; n.classList.add('out'); setTimeout(() => n.remove(), 260); };
        setTimeout(kill, life);
        return kill;
    }

    let readyKill = null;

    // ─── HUD ───────────────────────────────────────────────────────────────
    function renderHud(d) {
        const hud = $('#hud');
        if (!d.visible || !d.members) { hud.classList.add('hidden'); return; }
        hud.classList.remove('hidden');
        hud.style.setProperty('--accent', d.color || '#4f8cff');
        hud.innerHTML = '';
        d.members.forEach((m) => {
            const row = el('div', 'hud-m' + (m.dead ? ' dead' : ''));
            const hp = m.hp != null ? Math.round(m.hp * 100) : null;
            const dist = m.self ? '' : (m.dist != null ? (m.dist >= 1000 ? (m.dist / 1000).toFixed(1) + ' km' : Math.round(m.dist) + ' m') : '');
            row.innerHTML = `<div class="col"><div class="top"><span class="n">${m.leader ? ICON.crown + ' ' : ''}${esc(m.name)}</span><span class="d">${dist}</span></div>
                ${hp != null ? `<div class="hp"><i style="width:${hp}%;background:${hp < 30 ? 'var(--err)' : hp < 60 ? 'var(--warn)' : 'var(--ok)'}"></i></div>` : ''}</div>`;
            hud.append(row);
        });
    }

    // ─── Beskeder fra Lua ──────────────────────────────────────────────────
    window.addEventListener('message', ({ data }) => {
        switch (data.action) {
            case 'init':
                L = data.locale || {};
                applyLocale();
                if (data.hudPosition === 'right') $('#hud').classList.add('right');
                break;
            case 'open':
                Object.assign(state, {
                    team: data.team || null, invites: data.invites || [], me: data.me,
                    hud: data.hud, colors: data.colors || [], byId: data.byId, max: data.max,
                });
                $('#byIdWrap').classList.toggle('hidden', !state.byId);
                $('#inviteSheet').classList.add('hidden');
                $('#renameSheet').classList.add('hidden');
                $('#panel').classList.remove('hidden');
                render();
                break;
            case 'close':
                $('#panel').classList.add('hidden');
                break;
            case 'team':
                state.team = data.team || null;
                if (data.me) state.me = data.me;
                if (!$('#panel').classList.contains('hidden')) render();
                break;
            case 'invites':
                state.invites = data.invites || [];
                if (!$('#panel').classList.contains('hidden')) render();
                break;
            case 'inviteToast':
                if (data.hide) { if (toastsByTeam[data.teamId]) toastsByTeam[data.teamId](); break; }
                toastsByTeam[data.invite.teamId] = toast(data.text, 'info', { hint: data.hint, timeout: data.timeout });
                break;
            case 'readyCheck':
                if (readyKill) { readyKill(); readyKill = null; }
                if (data.active) {
                    readyKill = toast(data.label, 'warning', {
                        title: t('ready_check'), hint: data.leader ? '' : data.hint, timeout: data.timeout,
                    });
                }
                break;
            case 'toast':
                toast(data.text, data.type);
                break;
            case 'hud':
                renderHud(data);
                break;
        }
    });
})();
