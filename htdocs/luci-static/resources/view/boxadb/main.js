'use strict';
'require view';
'require rpc';
'require uci';

const callServiceList = rpc.declare({
	object: 'service',
	method: 'list',
	expect: { '': {} }
});

const callServiceSet = rpc.declare({
	object: 'service',
	function: 'set',
	params: [ 'name', 'json' ],
	expect: { '': {} }
});

// 两个跳转路径（真机确认）：iStore 商店装插件、mise 页配 node
const ISTORE_URL = 'admin/store/pages/store';
const MISE_URL = 'admin/services/mise';

function copyCmd() {
	return E('code', {
		'class': 'fake-button', 'tabindex': '0',
		'click': () => navigator.clipboard.writeText('is-opkg install app-meta-mise').then(() => alert('已复制'))
	}, 'is-opkg install app-meta-mise');
}

// 三态：running -> iframe；未启用 / 启用未运行 -> 按「是否已装运行时环境」分层引导
return view.extend({
	load() {
		return Promise.all([
			L.resolveDefault(callServiceList('boxadb'), {}),
			L.resolveDefault(uci.load('boxadb'), null),
			L.resolveDefault(uci.load('mise'), null),
		]);
	},

	// 分层引导：装了 mise 只缺 node -> 跳 mise 配置页；没装 mise -> 跳 iStore 商店
	runtimeGuide(miseInstalled) {
		if (miseInstalled) {
			return [
				E('p', {}, [
					'「运行时环境」已安装，还差一个 Node.js 24 环境：', ' ',
					E('a', {
						'class': 'cbi-button cbi-button-action',
						'href': L.url(MISE_URL), 'target': '_blank', 'rel': 'noopener'
					}, '前往运行时环境添加 Node.js')
				]),
				E('ol', { 'style': 'margin-left:1.5rem' }, [
					E('li', {}, '设置存储位置（若尚未设置）'),
					E('li', {}, '运行环境 → 添加 Node.js 24'),
					E('li', {}, '添加完成后回到本页重试启动')
				])
			];
		}
		return [
			E('p', {}, [
				'先到 iStore 商店安装「运行时环境」：', ' ',
				E('a', {
					'class': 'cbi-button cbi-button-action',
					'href': L.url(ISTORE_URL), 'target': '_blank', 'rel': 'noopener'
				}, '前往 iStore 商店')
			]),
			E('ol', { 'style': 'margin-left:1.5rem' }, [
				E('li', {}, ['安装「运行时环境」（或复制命令：', copyCmd(), '）']),
				E('li', {}, '打开它 → 设置存储位置 → 添加一个 Node.js 24 环境'),
				E('li', {}, '完成后回到本页继续')
			])
		];
	},

	render(data) {
		const [svc, , miseLoaded] = data;
		const enabled = uci.get('boxadb', 'main.enabled') === '1';
		const running = !!(svc && svc.boxadb && Object.keys(svc.boxadb.instances || {}).length);
		const miseInstalled = miseLoaded != null;

		if (running) {
			// iframe 走桥的 https：WebCrypto 生成 ADB 密钥要求 secure context；
			// 自签例外按 host:port 记，只能在顶层标签点，故有首次提示
			const tlsPort = uci.get('boxadb', 'main.tls_port') || '8768';
			const secureUrl = 'https://%s:%s/'.format(location.hostname, tlsPort);
			const dismissed = localStorage.getItem('boxadb-cert-hint') === '1';

			const hint = E('div', { 'class': 'alert-message warning' },
				E('div', { 'style': 'display:flex;justify-content:space-between;align-items:center;gap:1rem' }, [
					E('span', {}, [
						'首次使用：若下方框内空白，请', ' ',
						E('a', { 'href': secureUrl, 'target': '_blank' }, '在新标签页打开加密地址'),
						'，在证书警告页点「高级 → 继续访问」一次，然后回来刷新本页面——之后框内即可长期使用。'
					]),
					E('button', {
						'class': 'cbi-button cbi-button-link',
						'style': 'flex:none;border:0;background:none;cursor:pointer;font-size:1.1rem',
						'title': _('Dismiss'),
						'click': (ev) => {
							ev.preventDefault();
							localStorage.setItem('boxadb-cert-hint', '1');
							const h = ev.target.closest('.alert-message');
							if (h) h.remove();
						}
					}, '×')
				]));

			return E('div', { 'class': 'cbi-section' }, [ E('style', {}, '.cbi-page-actions{display:none!important}'),
				E('h2', {}, '盒子助手'),
				dismissed ? '' : hint,
				E('iframe', {
					'src': secureUrl,
					'style': 'width:100%;height:640px;border:1px solid var(--border-color, #ccc);border-radius:4px;'
				})
			]);
		}

		if (!enabled) {
			return E('div', { 'class': 'cbi-section' }, [ E('style', {}, '.cbi-page-actions{display:none!important}'),
				E('h2', {}, '盒子助手'),
				E('div', { 'class': 'alert-message warning' },
					'首次使用：盒子助手需要 Node.js 24 运行时环境（后端桥基于 Node.js 运行）。'),
				...this.runtimeGuide(miseInstalled),
				E('button', {
					'class': 'cbi-button cbi-button-positive',
					'click': (ev) => {
						ev.target.disabled = true;
						uci.set('boxadb', 'main.enabled', '1');
						return uci.commit('boxadb')
							.then(() => callServiceSet('boxadb', { restart: true }))
							.then(() => location.reload())
							.catch(() => location.reload());
					}
				}, '启用并启动服务')
			]);
		}

		return E('div', { 'class': 'cbi-section' }, [ E('style', {}, '.cbi-page-actions{display:none!important}'),
			E('h2', {}, '盒子助手'),
			E('div', { 'class': 'alert-message warning' },
				'服务已启用但未能启动，通常是还没准备好 Node.js 24 运行时环境。'),
			...this.runtimeGuide(miseInstalled),
			E('button', {
				'class': 'cbi-button',
				'click': (ev) => {
					ev.target.disabled = true;
					return callServiceSet('boxadb', { restart: true })
						.then(() => location.reload())
						.catch(() => location.reload());
				}
			}, '重试启动')
		]);
	}
});
