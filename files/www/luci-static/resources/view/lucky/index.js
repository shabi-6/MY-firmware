'use strict';
'require view';

return view.extend({
	render: function() {
		var host = window.location.hostname || '192.168.1.1';
		var panel = 'http://' + host + ':16601';
		var embed = (window.location.protocol === 'http:');

		var body = [
			E('h2', {}, [ 'Lucky 控制台' ]),
			E('div', { 'class': 'cbi-map-descr' },
			  'Lucky 以独立服务常驻运行（/usr/bin/lucky -c /etc/lucky），控制面板监听 16601，转发规则占用 30000–30005 端口。'),
			E('div', { 'class': 'cbi-section' }, [
				E('p', {}, [ E('strong', {}, '控制面板：'), E('a', { href: panel, target: '_blank', rel: 'noopener' }, panel) ]),
				E('p', {}, [ E('strong', {}, '转发规则端口：'), '30000 / 30001 / 30002 / 30003 / 30004 / 30005' ]),
				E('p', {}, [
					E('button', { 'class': 'btn cbi-button cbi-button-action',
					  click: function(ev) { ev.preventDefault(); window.open(panel, '_blank', 'noopener'); } },
					  '在新窗口打开控制台')
				])
			])
		];

		if (embed)
			body.push(E('div', { 'class': 'cbi-section' }, [
				E('iframe', { src: panel, style: 'width:100%;height:78vh;border:1px solid rgba(127,127,127,.35);border-radius:6px' })
			]));
		else
			body.push(E('div', { 'class': 'cbi-section' },
			  '当前通过 HTTPS 访问 LuCI，浏览器会拦截内网 HTTP 页面嵌入，请用上方按钮在新窗口打开。'));

		return E('div', { 'class': 'cbi-map' }, body);
	},

	handleSaveApply: null,
	handleSave: null,
	handleReset: null
});
