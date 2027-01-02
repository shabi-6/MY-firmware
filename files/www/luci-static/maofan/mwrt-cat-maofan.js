/* mwrt-cat-maofan.js —— Mwrt 笼中猫在 maofan 主题上的适配胶水层
 * 作者已授权用户个人使用其猫咪代码与美术。本文件只做 DOM/解锁适配，
 * 不改 mwrt-cat-art.js 的绘制逻辑；mwrt-catcage.js 仅把笼子/布偶的
 * 尺寸上限常量放大一倍（MAX_CH、PLUSH_SMAX），玩法逻辑未动。
 * maofan 是顶部导航布局，没有 argon 的 .main .main-left 侧栏空闲区，
 * 这里造一个透明浮动猫区供 catcage 挂载（565×619，小屏按屏宽缩放）。
 * 猫区可按住拖动到任意位置，位置存 localStorage 的 mf-cat-pos，
 * 刷新后恢复；拖动（位移>8px）不弹卡、不计破笼点击，原地轻点照常。
 * 布偶态原有抓取拖拽与容器拖动协调：位移超过阈值后由容器拖动接管，
 * 先给布偶拖拽层发 pointercancel 安全松手，再移动整个猫区；
 * 小位移轻点仍是布偶的爱心/喵~，不冲突。
 * 点击猫咪弹出信息卡片（数据来自 /cgi-bin/cat-status），点卡片外或 ✕ 关闭；
 * 卡内「🐾 养猫攻略」按钮在当前页面内弹出深色极光大卡片（模态浮层，
 * 数据来自 /cgi-bin/cat-proxy），点遮罩/✕/Esc 关闭，不跳转页面（/cat.html 保留备用）；
 * 卡片跟随猫区位置弹出并夹在屏幕内。
 * 解锁适配：无 Mwrt 认证系统，破笼后直接庆祝并变布偶猫，
 * 用 localStorage 的 mwrt-cat-unlocked 记住，刷新后仍是布偶猫。
 * 想重新玩笼子：浏览器控制台执行 localStorage.removeItem('mwrt-cat-unlocked') 后刷新。
 * 想把猫放回左下角：localStorage.removeItem('mf-cat-pos') 后刷新。 */
(function () {
	'use strict';
	try {
		if (window.__mfCatGlue) return;
		window.__mfCatGlue = true;

		try {
			if (localStorage.getItem('mwrt-cat-unlocked') === null)
				localStorage.setItem('mwrt-cat-unlocked', '0');
		} catch (e) {}

		window.MwrtUnlock = {
			open: function () {
				try { localStorage.setItem('mwrt-cat-unlocked', '1'); } catch (e) {}
				setTimeout(function () {
					var ev;
					try { ev = new CustomEvent('mwrt-unlock-ok'); }
					catch (e) {
						ev = document.createEvent('CustomEvent');
						ev.initCustomEvent('mwrt-unlock-ok', false, false, null);
					}
					window.dispatchEvent(ev);
				}, 60);
			}
		};

		var card = null, cardOpen = false, main = null, followTimer = null;
		var BASE_W = 565, BASE_H = 619, POS_KEY = 'mf-cat-pos', DRAG_MIN = 8;
		var pos = null;		/* {x,y} 猫区左上角（视口坐标） */

		function clamp(v, a, b) { return v < a ? a : (v > b ? b : v); }
		function vw() { return window.innerWidth || document.documentElement.clientWidth || BASE_W; }
		function vh() { return window.innerHeight || document.documentElement.clientHeight || BASE_H; }

		function catSize() {
			var w = Math.min(BASE_W, vw() - 16, vw() < 768 ? 180 : BASE_W);
			var h = w * BASE_H / BASE_W;
			if (h > vh() - 16) { h = vh() - 16; w = h * BASE_W / BASE_H; }
			return { w: Math.max(160, Math.floor(w)), h: Math.max(175, Math.floor(h)) };
		}

		function clampPos() {
			var s = catSize();
			pos.x = clamp(pos.x, 0, Math.max(0, vw() - s.w));
			pos.y = clamp(pos.y, 0, Math.max(0, vh() - s.h));
		}

		function applyPos() {
			if (!main || !pos) return;
			var s = catSize();
			clampPos();
			main.style.width = s.w + 'px';
			main.style.height = s.h + 'px';
			main.style.left = pos.x + 'px';
			main.style.top = pos.y + 'px';
			main.style.bottom = 'auto';
			if (cardOpen) positionCard();
		}

		function savePos() {
			try { localStorage.setItem(POS_KEY, JSON.stringify({ x: Math.round(pos.x), y: Math.round(pos.y) })); } catch (e) {}
		}

		function loadPos() {
			var s = catSize();
			pos = { x: 14, y: Math.max(0, vh() - s.h - 14) };
			try {
				var raw = localStorage.getItem(POS_KEY);
				if (raw) {
					var p = JSON.parse(raw);
					if (p && isFinite(p.x) && isFinite(p.y)) pos = { x: +p.x, y: +p.y };
				}
			} catch (e) {}
			clampPos();
		}

		function esc(s) {
			return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
				return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
			});
		}

		function fmtUptime(sec) {
			sec = +sec || 0;
			var d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600), m = Math.floor(sec % 3600 / 60);
			return (d ? d + ' 天 ' : '') + h + ' 小时 ' + m + ' 分';
		}

		function fmtBytes(n) {
			if (n == null || !isFinite(n)) return '—';
			var u = ['B', 'KB', 'MB', 'GB', 'TB'], i = 0;
			while (n >= 1024 && i < u.length - 1) { n /= 1024; i++; }
			return (i === 0 ? Math.round(n) : n.toFixed(2)) + ' ' + u[i];
		}

		function row(k, v) {
			return '<div style="display:flex;justify-content:space-between;padding:5px 0;border-bottom:1px solid rgba(30,35,55,.08)">' +
				'<span style="color:#7a8199">' + k + '</span><b style="color:#232838;font-weight:600">' + v + '</b></div>';
		}

		/* 卡片锚定猫本体头顶：catcage 的 .mwrt-cat-hit 命中区正好罩住
		 * 笼子/猫，取它的实时位置；猫在猫区底部活动，不能按猫区顶部算。
		 * 命中区不可用时退回猫区底部居中估算。 */
		function catAnchor() {
			try {
				var hit = main && main.querySelector('.mwrt-cat-hit');
				if (hit) {
					var r = hit.getBoundingClientRect();
					if (r.width > 10 && r.height > 10)
						return { cx: r.left + r.width / 2, top: r.top, bottom: r.bottom };
				}
			} catch (e) {}
			var s = catSize();
			return { cx: pos.x + s.w / 2, top: pos.y + s.h * 0.55, bottom: pos.y + s.h };
		}

		function positionCard() {
			if (!card || !pos) return;
			var cw = card.offsetWidth || 280, ch = card.offsetHeight || 240;
			var a = catAnchor();
			var x = clamp(a.cx - cw / 2, 8, Math.max(8, vw() - cw - 8));
			var y = a.top - ch - 8;						/* 紧贴猫头顶上方 */
			if (y < 8) y = a.bottom + 8;				/* 头顶空间不够才放猫下方 */
			y = clamp(y, 8, Math.max(8, vh() - ch - 8));
			card.style.left = x + 'px';
			card.style.top = y + 'px';
			card.style.bottom = 'auto';
		}

		function renderCard(html) {
			if (card) { card.innerHTML = html; if (cardOpen) positionCard(); }
		}

		function loadCard() {
			renderCard('<div style="color:#5a6278;padding:6px 2px">猫咪正在打听消息…</div>');
			fetch('/cgi-bin/cat-status', { cache: 'no-store', headers: { 'X-Sysauth': (window.L && L.env && L.env.sessionid) || '' } })
				.then(function (r) { if (!r.ok) throw new Error(r.status); return r.json(); })
				.then(function (d) {
					var proxy = d.proxy_enabled ? (d.singbox ? '出门中' : '已开启 · 核心未运行') : '午睡中（未开启）';
					var html = '<div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px">' +
						'<b style="font-size:15px;color:#232838">🐱 猫咪情报</b>' +
						'<span id="mf-cat-close" style="cursor:pointer;color:#7a8199;font-size:16px;line-height:1;padding:2px 4px">✕</span></div>';
					html += row('代理状态', esc(proxy));
					if (d.node) html += row('当前节点', esc(d.node));
					html += row('代理延迟', d.latency_ms == null ? '—' : d.latency_ms + ' ms');
					html += row('eth2 总下载', '↓ ' + fmtBytes(d.eth2_rx_bytes));
					html += row('eth2 总上传', '↑ ' + fmtBytes(d.eth2_tx_bytes));
					html += '<div style="display:flex;justify-content:space-between;padding:5px 0">' +
						'<span style="color:#7a8199">运行时间</span><b style="color:#232838;font-weight:600">' + fmtUptime(d.uptime_sec) + '</b></div>';
					html += '<button type="button" id="mf-cat-guide-btn" style="display:block;width:100%;text-align:center;margin-top:10px;padding:9px;border:none;cursor:pointer;border-radius:12px;' +
						'background:linear-gradient(90deg,#7c6cff,#b06cff);color:#fff;font-weight:700;font-size:13px">🐾 养猫攻略</button>';
					renderCard(html);
					var c = document.getElementById('mf-cat-close');
					if (c) c.addEventListener('click', function (e) { e.stopPropagation(); closeCard(); });
					var g = document.getElementById('mf-cat-guide-btn');
					if (g) g.addEventListener('click', function (e) { e.stopPropagation(); e.preventDefault(); openGuide(); });
				})
				.catch(function () {
					renderCard('<div style="color:#c04545;padding:6px 2px">没打听到消息，稍后再点猫咪试试。</div>');
				});
		}

		function openCard() {
			if (!card) return;
			cardOpen = true;
			card.style.display = 'block';
			positionCard();
			if (!followTimer) followTimer = setInterval(function () { if (cardOpen) positionCard(); }, 80);
			loadCard();
		}
		function closeCard() {
			if (!card) return;
			cardOpen = false;
			card.style.display = 'none';
			if (followTimer) { clearInterval(followTimer); followTimer = null; }
		}


		/* ── 养猫攻略大卡片（模态浮层）──
		 * 深色极光风与 /cat.html 一致，内容同攻略页：状态/模式/当前节点组/
		 * 节点清单（仅备注名+协议）/延迟测速/流量/uptime，
		 * 数据走只读 /cgi-bin/cat-proxy。点遮罩、✕ 或 Esc 关闭，不跳转。 */
		var guideMask = null, guideOpen = false, guideNodes = [], guideDelays = {}, guideTesting = false, guideAutoTested = false;

		function grow(k, id) {
			return '<div style="display:flex;justify-content:space-between;padding:8px 2px;' +
				'border-bottom:1px solid rgba(255,255,255,.08);font-size:14px">' +
				'<span style="color:#a5a8d8">' + k + '</span><b id="' + id + '" style="font-weight:600">—</b></div>';
		}

		function buildGuide() {
			if (guideMask) return;
			var st = document.createElement('style');
			st.id = 'mf-guide-style';
			st.appendChild(document.createTextNode([
				'#mf-guide-mask{position:fixed;inset:0;z-index:1000;display:none;align-items:center;justify-content:center;',
				'background:rgba(10,10,30,.55);backdrop-filter:blur(4px);-webkit-backdrop-filter:blur(4px);padding:12px;box-sizing:border-box}',
				'#mf-guide-card{width:640px;max-width:calc(100vw - 24px);max-height:calc(100dvh - 24px);overflow-y:auto;box-sizing:border-box;',
				'color:#eef0ff;background:linear-gradient(160deg,#141433 0%,#1d1b4b 45%,#2a1a5e 100%);',
				'border:1px solid rgba(255,255,255,.16);border-radius:22px;padding:20px 16px 24px;',
				'box-shadow:0 24px 64px rgba(5,5,25,.55);font-size:14px;-webkit-overflow-scrolling:touch}',
				'#mf-guide-card .gsec{background:rgba(255,255,255,.07);border:1px solid rgba(255,255,255,.13);border-radius:20px;padding:16px;margin-bottom:14px}',
				'#mf-guide-card .gnode{display:flex;justify-content:space-between;align-items:center;padding:8px 10px;border-radius:12px;font-size:14px;gap:8px}',
				'#mf-guide-card .gnode:nth-child(odd){background:rgba(255,255,255,.05)}',
				'#mf-guide-card .gtag{font-size:11px;color:#8f93c9;border:1px solid rgba(255,255,255,.18);border-radius:20px;padding:1px 8px;margin-left:8px;white-space:nowrap}',
				'#mf-guide-card .gauto{color:#ffd98a;border-color:rgba(255,217,138,.4)}',
				'#mf-guide-card .gcur{color:#8affc1;border-color:rgba(138,255,193,.5)}',
				'#mf-guide-card .gdelay{color:#cfd2ff;font-size:13px;white-space:nowrap;min-width:64px;text-align:right}',
				'#mf-guide-card .gnode-cur{background:rgba(138,255,193,.10)!important}'
			].join('')));
			document.head.appendChild(st);

			guideMask = document.createElement('div');
			guideMask.id = 'mf-guide-mask';
			guideMask.innerHTML =
				'<div id="mf-guide-card" role="dialog" aria-label="养猫攻略">' +
				'<div style="display:flex;justify-content:space-between;align-items:flex-start">' +
				'<div><div style="font-size:20px;font-weight:700">🐾 养猫攻略</div>' +
				'<div style="color:#a5a8d8;font-size:13px;margin-top:2px">猫咪出门记 · 后端 PassWall + sing-box</div></div>' +
				'<span id="mf-guide-close" style="cursor:pointer;color:#a5a8d8;font-size:18px;line-height:1;padding:4px 6px">✕</span></div>' +
				'<div class="gsec" style="margin-top:14px;text-align:center">' +
				'<div id="mf-guide-face" style="font-size:56px;line-height:1.15">🐱</div>' +
				'<div id="mf-guide-status" style="font-size:17px;font-weight:700;margin-top:4px">猫咪正在打听…</div>' +
				'<div id="mf-guide-sub" style="color:#a5a8d8;font-size:13px;margin-top:3px"></div></div>' +
				'<div class="gsec">' +
				grow('出门模式', 'mf-guide-mode') +
				grow('当前猫窝（节点组）', 'mf-guide-current') +
				grow('当前节点', 'mf-guide-node') +
				grow('出门速度（代理延迟）', 'mf-guide-latency') +
				grow('eth2 总下载', 'mf-guide-rx') +
				grow('eth2 总上传', 'mf-guide-tx') +
				'<div style="display:flex;justify-content:space-between;padding:8px 2px;font-size:14px">' +
				'<span style="color:#a5a8d8">猫咪醒着的时间</span><b id="mf-guide-uptime" style="font-weight:600">—</b></div></div>' +
				'<button type="button" id="mf-guide-test" style="display:block;width:100%;padding:13px;border:none;border-radius:16px;' +
				'font-size:15px;font-weight:700;cursor:pointer;background:linear-gradient(90deg,#7c6cff,#b06cff);color:#fff;margin-bottom:14px">🏃 让猫咪跑一圈测速</button>' +
				'<div class="gsec"><div style="font-size:15px;font-weight:700;margin-bottom:10px;color:#cfd2ff">🧺 猫窝清单（节点）</div>' +
				'<div id="mf-guide-nodes">加载中…</div></div>' +
				'<div style="font-size:12px;color:#8f93c9;text-align:center;line-height:1.7">' +
				'开关与切节点请在 <a href="/cgi-bin/luci/admin/services/passwall" style="color:#b9bcff">PassWall 页面</a> 操作，避免远程误操作断网。</div>' +
				'</div>';
			document.body.appendChild(guideMask);

			guideMask.addEventListener('click', function (e) {
				e.stopPropagation();
				if (e.target === guideMask) closeGuide();
			});
			document.getElementById('mf-guide-close').addEventListener('click', function (e) {
				e.stopPropagation(); closeGuide();
			});
			document.getElementById('mf-guide-test').addEventListener('click', function (e) {
				e.stopPropagation(); guideTest();
			});
			document.addEventListener('keydown', function (e) {
				if (guideOpen && (e.key === 'Escape' || e.keyCode === 27)) closeGuide();
			});
		}

		function guideSet(id, txt) {
			var el = document.getElementById(id);
			if (el) el.textContent = txt;
		}

		function guideLoad() {
			fetch('/cgi-bin/cat-proxy', { cache: 'no-store', headers: { 'X-Sysauth': (window.L && L.env && L.env.sessionid) || '' } })
				.then(function (r) { if (!r.ok) throw new Error(r.status); return r.json(); })
				.then(function (d) {
					var out = d.proxy_enabled && d.singbox;
					guideSet('mf-guide-face', out ? '😺' : '😴');
					guideSet('mf-guide-status', out ? '猫咪出门中' :
						(d.proxy_enabled ? '猫咪醒了但没出门（核心未运行）' : '猫咪午睡中（代理未开启）'));
					guideSet('mf-guide-sub', out ? '代理运行正常' : '去 PassWall 页面看看');
					guideSet('mf-guide-mode', d.mode || '—');
					guideSet('mf-guide-current', d.current || '—');
					guideSet('mf-guide-node', d.current_node || '—');
					guideSet('mf-guide-rx', '↓ ' + fmtBytes(d.eth2_rx_bytes));
					guideSet('mf-guide-tx', '↑ ' + fmtBytes(d.eth2_tx_bytes));
					guideSet('mf-guide-uptime', fmtUptime(d.uptime_sec));
					guideNodes = d.nodes || [];
					var html = '';
					guideNodes.forEach(function (n) {
						var dl = guideDelays[n.idx] != null ? guideDelays[n.idx] :
							(n.delay_ms != null ? n.delay_ms + ' ms' : '—');
						html += '<div class="gnode' + (n.is_current ? ' gnode-cur' : '') + '"><span>' + esc(n.name) +
							(n.is_current ? '<span class="gtag gcur">当前</span>' : '') +
							(n.in_auto ? '<span class="gtag gauto">自动切换组</span>' : '') +
							'<span class="gtag">' + esc(n.protocol) + '</span></span>' +
							'<span class="gdelay" id="mf-node-delay-' + n.idx + '">' + dl + '</span></div>';
					});
					var box = document.getElementById('mf-guide-nodes');
					if (box) box.innerHTML = html || '没有节点';
					if (!guideAutoTested) { guideAutoTested = true; guideTestNodes(); }
				})
				.catch(function () { guideSet('mf-guide-status', '没打听到消息，关掉再打开试试'); });
		}

		function guideTest() {
			guideSet('mf-guide-latency', '测速中…');
			fetch('/cgi-bin/cat-proxy?action=test', { cache: 'no-store', headers: { 'X-Sysauth': (window.L && L.env && L.env.sessionid) || '' } })
				.then(function (r) { if (!r.ok) throw new Error(r.status); return r.json(); })
				.then(function (d) { guideSet('mf-guide-latency', d.latency_ms == null ? '测不通' : d.latency_ms + ' ms'); })
				.catch(function () { guideSet('mf-guide-latency', '测速失败'); });
			guideTestNodes();
		}

		function guideTestNodes() {
			if (guideTesting || !guideNodes.length) return;
			guideTesting = true;
			var queue = guideNodes.map(function (n) { return n.idx; });
			queue.forEach(function (idx) {
				guideDelays[idx] = '测速中…';
				guideSet('mf-node-delay-' + idx, '测速中…');
			});
			var active = 0;
			function next() {
				while (active < 6 && queue.length) {
					(function (idx) {
						active++;
						fetch('/cgi-bin/cat-proxy?action=delay&idx=' + idx, { cache: 'no-store', headers: { 'X-Sysauth': (window.L && L.env && L.env.sessionid) || '' } })
							.then(function (r) { if (!r.ok) throw new Error(r.status); return r.json(); })
							.then(function (d) {
								guideDelays[idx] = d.latency_ms == null ? '测不通' : d.latency_ms + ' ms';
							})
							.catch(function () { guideDelays[idx] = '测不通'; })
							.then(function () {
								guideSet('mf-node-delay-' + idx, guideDelays[idx]);
								active--; next();
							});
					})(queue.shift());
				}
				if (!queue.length && active === 0) {
					guideTesting = false;
					guideLoad(); /* 刷新当前节点高亮，延迟由 guideDelays 保留 */
				}
			}
			next();
		}

		function openGuide() {
			buildGuide();
			guideOpen = true;
			guideMask.style.display = 'flex';
			guideAutoTested = false; guideDelays = {};
			guideLoad();
			guideTest();
		}
		function closeGuide() {
			guideOpen = false;
			if (guideMask) guideMask.style.display = 'none';
		}

		function build() {
			if (document.querySelector('.mf-cat-main')) return;
			var st = document.createElement('style');
			st.id = 'mf-cat-style';
			st.appendChild(document.createTextNode([
				'.mf-cat-main{position:fixed;left:14px;top:0;width:565px;height:619px;z-index:900;pointer-events:none;background:transparent;border:none;box-shadow:none}',
				'.mf-cat-main .main-left{display:flex;flex-direction:column;height:100%;background:transparent;border:none;box-shadow:none;border-radius:0;backdrop-filter:none;-webkit-backdrop-filter:none}',
				'.mf-cat-main .mwrt-cat-hit{touch-action:none!important;cursor:grab}',
				'#mf-cat-card{position:fixed;left:14px;top:0;width:248px;max-width:calc(100vw - 28px);z-index:901;display:none;',
				'background:rgba(238,240,244,.97);border:1px solid rgba(30,35,55,.10);border-radius:16px;',
				'box-shadow:0 12px 36px rgba(30,35,60,.18);padding:14px 16px;font-size:13px;color:#232838;',
				'backdrop-filter:blur(8px);-webkit-backdrop-filter:blur(8px)}'
			].join('')));
			document.head.appendChild(st);

			main = document.createElement('div');
			main.className = 'main mf-cat-main';
			var left = document.createElement('div');
			left.className = 'main-left';
			main.appendChild(left);
			document.body.appendChild(main);

			card = document.createElement('div');
			card.id = 'mf-cat-card';
			document.body.appendChild(card);

			loadPos();
			applyPos();
			window.addEventListener('resize', applyPos);
			window.addEventListener('orientationchange', function () { setTimeout(applyPos, 60); });

			/* ── 拖动整个猫区 ──
			 * 捕获阶段监听：位移超过阈值才接管，之前不拦截，
			 * 轻点照常走破笼计数/布偶爱心/弹卡。接管时先给布偶拖拽层
			 * 发 pointercancel 让它安全松手，再移动容器；松手后吞掉
			 * 紧随的 click，避免拖完误弹卡/误计破笼。 */
			var drag = null, suppressClick = false;

			function cancelPlushDrag(id) {
				try {
					var hit = main.querySelector('.mwrt-cat-hit');
					if (!hit) return;
					var ev;
					try { ev = new PointerEvent('pointercancel', { pointerId: id, bubbles: false, cancelable: true }); }
					catch (e2) {
						ev = document.createEvent('Event');
						ev.initEvent('pointercancel', false, true);
						ev.pointerId = id;
					}
					hit.dispatchEvent(ev);
				} catch (e) {}
			}

			document.addEventListener('pointerdown', function (e) {
				if (drag || !main.contains(e.target)) return;
				if (e.pointerType === 'mouse' && e.button !== 0) return;
				drag = { id: e.pointerId, sx: e.clientX, sy: e.clientY, ox: pos.x, oy: pos.y, on: false };
			}, true);

			document.addEventListener('pointermove', function (e) {
				if (!drag || e.pointerId !== drag.id) return;
				var dx = e.clientX - drag.sx, dy = e.clientY - drag.sy;
				if (!drag.on) {
					if (Math.sqrt(dx * dx + dy * dy) <= DRAG_MIN) return;
					drag.on = true;
					cancelPlushDrag(drag.id);
				}
				pos.x = drag.ox + dx;
				pos.y = drag.oy + dy;
				applyPos();
				if (e.cancelable) e.preventDefault();
				e.stopPropagation();
			}, true);

			function endDrag(e) {
				if (!drag || e.pointerId !== drag.id) return;
				var was = drag.on;
				drag = null;
				if (was) {
					suppressClick = true;
					savePos();
					if (e.cancelable) e.preventDefault();
					e.stopPropagation();
				}
			}
			document.addEventListener('pointerup', endDrag, true);
			document.addEventListener('pointercancel', function (e) {
				if (!drag || e.pointerId !== drag.id) return;
				if (drag.on) { suppressClick = true; savePos(); }
				drag = null;
			}, true);

			/* 点击猫区弹卡；拖动后的 click 吞掉。卡片已开时点猫不关闭，
			 * 避免连点破笼时卡片反复开关；点卡片外或 ✕ 关闭。 */
			document.addEventListener('click', function (e) {
				if (suppressClick) {
					suppressClick = false;
					e.preventDefault();
					e.stopPropagation();
					return;
				}
				if (guideMask && guideMask.contains(e.target)) return;
				var inCat = main.contains(e.target);
				var inCard = card.contains(e.target);
				if (inCat) { if (!cardOpen) openCard(); }
				else if (!inCard && cardOpen) closeCard();
			}, true);
		}

		if (document.body)
			build();
		else
			document.addEventListener('DOMContentLoaded', build);
	} catch (e) {}
}());
