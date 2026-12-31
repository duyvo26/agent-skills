#!/usr/bin/lua

local ip = os.getenv("REMOTE_ADDR") or ""
local mac = ""
local f = io.open("/proc/net/arp", "r")
if f then
	for line in f:lines() do
		local a, b, c, d, e, iface = line:match("^(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)")
		if a == ip and c ~= "0x0" then
			mac = d:lower()
			break
		end
	end
	f:close()
end
local qmac = (os.getenv("QUERY_STRING") or ""):match("mac=([%x:]+)")
if mac == "" and qmac then mac = qmac:lower() end
if not mac:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x$") then mac = "" end

local ua = os.getenv("HTTP_USER_AGENT") or ""
local is_mobile = ua:match("iPhone") or ua:match("iPad") or ua:match("iPod")
	or ua:match("Android") or ua:match("Mobile") or ua:match("Windows Phone")
	or ua:match("Opera Mini") or ua:match("IEMobile")
local hint = is_mobile
	and "Sau khi bấm Kết nối, bạn có thể đóng cửa sổ này và sử dụng Internet."
	or "Sau khi bấm Kết nối, trang chủ vuonsamvodung.com sẽ tự động mở."

local products = {
	{ "Trà Gừng Đen Vườn Hoa Sâm Võ Dũng", "Đặc sản Vĩnh Long · Hộp 15 túi lọc", "60,000đ", "/img/p1.jpg",
		{ "Mỡ máu", "Dạ dày / trào ngược", "Xương khớp", "Cục máu đông" } },
	{ "Trà Hoa Nhân Sâm Bố Chính - Võ Dũng", "Hộp 15 túi lọc · 1,7g/túi · OCOP 3 sao", "70,000đ", "/img/p2.jpg",
		{ "Mất ngủ / dễ ngủ", "Huyết áp", "Tiểu đường", "Kinh nguyệt", "Dẻo dai" } },
	{ "Trà Cây Thuốc Dòi Tím", "Túi lọc · Hộp 15 gói", "40,000đ", "/img/p3.jpg",
		{ "Ho lâu năm", "Ho lao", "Viêm họng", "Mát gan", "Thông tiếu", "Thông sữa" } },
}

local cards = ""
for _, p in ipairs(products) do
	local chips = ""
	for _, s in ipairs(p[5]) do
		chips = chips .. '<span class="chip">' .. s .. '</span>'
	end
	cards = cards ..
		'<article class="card">' ..
			'<div class="thumb"><img src="' .. p[4] .. '" alt="' .. p[1] .. '"></div>' ..
			'<div class="info">' ..
				'<span class="tag">Sản phẩm OCOP</span>' ..
				'<div class="pname">' .. p[1] .. '</div>' ..
				'<div class="psub">' .. p[2] .. '</div>' ..
				'<div class="suplabel">Hỗ trợ:</div>' ..
				'<div class="chips">' .. chips .. '</div>' ..
				'<div class="price">' .. p[3] .. '</div>' ..
			'</div>' ..
		'</article>'
end

io.write("Content-Type: text/html; charset=utf-8\r\n")
io.write("Cache-Control: no-store, no-cache, must-revalidate\r\n")
io.write("Pragma: no-cache\r\n\r\n")

io.write([[
<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#2c1608">
<title>Kết nối WiFi - Trà Hoa Sâm Võ Dũng | OCOP Trà Ôn</title>
<style>
:root{--red:#c81e1e;--red-dark:#8f1414;--gold:#f1b211;--gold-light:#ffd66b;--brown:#2d1a0d;--ink:#23170f;--muted:#74675c;--cream:#ffffff;--paper:#ffffff;--line:#eadcc8;--shadow:0 18px 45px -22px rgba(63,36,16,.35)}
*{box-sizing:border-box;margin:0;padding:0}
html{scroll-behavior:smooth}
body{font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Arial,sans-serif;background:#ffffff;color:var(--ink);line-height:1.5}
a{text-decoration:none;color:inherit}
.wrap{max-width:980px;margin:0 auto;padding:0 16px}
header{background:#fff;border-bottom:1px solid var(--line)}
.hrow{display:flex;align-items:center;gap:12px;padding:11px 0}
.logo{width:46px;height:46px;object-fit:contain;border-radius:12px;background:var(--brown);flex:none;box-shadow:0 6px 14px -8px rgba(45,26,13,.5)}
.brand strong{display:block;font-family:Georgia,'Times New Roman','Noto Serif',serif;font-size:17px;color:var(--brown);line-height:1.2}
.brand small{display:block;font-size:9px;font-weight:800;letter-spacing:1.5px;text-transform:uppercase;color:var(--red);margin-top:2px}
.wifibadge{margin-left:auto;background:#2d1a0d;color:#ffe3a3;border:1px solid rgba(255,214,107,.35);font-size:10px;font-weight:700;padding:6px 10px;border-radius:999px;white-space:nowrap}
@media(max-width:420px){.hrow{gap:8px}.logo{width:40px;height:40px}.brand strong{font-size:15px}.brand small{font-size:8px;letter-spacing:1px}.wifibadge{font-size:8px;padding:5px 7px}}
.hero{position:relative;overflow:hidden;background:linear-gradient(135deg,#2c1608 0%,#6b2412 55%,#a51c1c 120%);color:#fff;padding:28px 0 30px}
.hero:before{content:'';position:absolute;right:-90px;top:-90px;width:320px;height:320px;border-radius:50%;background:radial-gradient(circle,rgba(255,214,107,.3),transparent 70%)}
.hero:after{content:'';position:absolute;left:-80px;bottom:-120px;width:280px;height:280px;border-radius:50%;background:radial-gradient(circle,rgba(200,30,30,.4),transparent 70%)}
.hero-grid{display:grid;grid-template-columns:minmax(0,1fr) 215px;gap:18px;align-items:center;position:relative;z-index:1}
@media(max-width:680px){.hero-grid{grid-template-columns:1fr}.hero-visual{display:none}}
.kicker{display:inline-block;font-size:10px;font-weight:800;letter-spacing:1.8px;text-transform:uppercase;color:var(--gold-light);border:1px solid rgba(255,214,107,.5);padding:6px 12px;border-radius:999px;margin-bottom:14px;background:rgba(255,255,255,.06)}
.hero h1{font-family:Georgia,'Times New Roman','Noto Serif',serif;font-size:clamp(26px,3.7vw,38px);line-height:1.18;letter-spacing:-.5px;margin-bottom:8px}
.hero h1 em{font-style:italic;color:var(--gold-light)}
.hero p{font-size:13px;color:rgba(255,255,255,.88);max-width:600px;margin-bottom:11px}
.benefits{display:flex;flex-wrap:wrap;gap:7px;margin:0 0 12px;position:relative;z-index:1}
.benefits span{display:inline-flex;align-items:center;gap:6px;background:linear-gradient(135deg,#fff8e8,#ffe8a8);border:1.5px solid var(--gold-light);color:#6b1d0d;font-size:13px;font-weight:800;padding:7px 11px;border-radius:999px;box-shadow:0 10px 20px -14px rgba(0,0,0,.55)}
.benefits span:before{content:'\2713';display:inline-flex;align-items:center;justify-content:center;width:17px;height:17px;border-radius:50%;background:var(--red);color:#fff;font-size:10px;font-weight:800}
.steps{display:flex;gap:8px;flex-wrap:wrap;position:relative;z-index:1}
.step{display:flex;align-items:center;gap:7px;background:rgba(255,255,255,.1);border:1px solid rgba(255,255,255,.22);border-radius:999px;padding:8px 11px;font-size:12px;font-weight:700;color:#fff;white-space:nowrap}
.step .num{width:21px;height:21px;border-radius:50%;background:var(--gold-light);color:var(--brown);display:flex;align-items:center;justify-content:center;font-size:12px;font-weight:800;flex:none}
.step .arr{display:inline-block;font-size:17px;line-height:1;animation:bob 1.2s ease-in-out infinite}
.hero-visual{position:relative;width:215px;height:235px}
.hv-ring{position:absolute;right:2px;top:18px;width:194px;height:194px;border-radius:50%;border:1px solid rgba(255,214,107,.45);background:radial-gradient(circle,rgba(255,214,107,.22),transparent 68%)}
.hv-card{position:absolute;background:#fff;padding:5px;border-radius:16px;box-shadow:0 24px 40px -18px rgba(0,0,0,.55);overflow:hidden}
.hv-card img{display:block;width:100%;aspect-ratio:1/1;object-fit:cover;border-radius:12px}
.hv-main{width:158px;height:158px;right:28px;top:32px;transform:rotate(3deg);z-index:2}
.hv-badge{position:absolute;left:10px;top:10px;background:var(--gold-light);color:var(--brown);font-size:8px;font-weight:800;padding:4px 7px;border-radius:999px;letter-spacing:.4px;text-transform:uppercase}
.hv-side{width:98px;height:98px;opacity:.96}
.hv-left{left:0;top:104px;transform:rotate(-7deg);z-index:1}
.hv-right{right:0;bottom:12px;width:92px;height:92px;transform:rotate(7deg);z-index:3}
section{padding:22px 0 8px}
.grid{display:grid;grid-template-columns:1fr;gap:14px}
@media(min-width:720px){.grid{grid-template-columns:repeat(3,minmax(0,1fr));gap:18px}}
.card{display:flex;flex-direction:row;background:var(--paper);border:1px solid var(--line);border-radius:20px;overflow:hidden;box-shadow:0 8px 26px -18px rgba(63,36,16,.3);transition:transform .15s,box-shadow .15s}
.card:hover{transform:translateY(-2px);box-shadow:0 16px 34px -20px rgba(63,36,16,.4)}
.thumb{width:124px;flex:none;background:#fff;display:flex;align-items:center;justify-content:center;padding:8px}
.thumb img{width:100%;aspect-ratio:1/1;object-fit:contain;border-radius:14px;background:#fff}
.info{padding:13px 14px;display:flex;flex-direction:column;flex:1;min-width:0}
@media(min-width:720px){.card{flex-direction:column}.thumb{width:auto;padding:14px 14px 0;background:#fff}.thumb img{width:100%;aspect-ratio:4/3;object-fit:contain;background:#fff;border-radius:14px}.info{padding:14px 16px 16px}}
.tag{font-size:9px;font-weight:800;letter-spacing:1.1px;text-transform:uppercase;color:#a06a34}
.pname{font-family:Georgia,'Times New Roman','Noto Serif',serif;font-size:16px;font-weight:700;color:var(--brown);line-height:1.28;margin:5px 0 3px}
.psub{font-size:11px;color:var(--muted);margin:0 0 7px;line-height:1.35}
.suplabel{font-size:11px;font-weight:800;color:#7f1d1d;margin-bottom:5px;letter-spacing:.2px;text-transform:uppercase}
.chips{display:flex;flex-wrap:wrap;gap:5px;margin-bottom:10px}
.chip{background:#ffe8e8;border:1.5px solid #f6b4b4;color:#991b1b;font-size:12px;font-weight:800;line-height:1.25;padding:5px 8px;border-radius:999px}
.price{font-size:18px;font-weight:800;color:var(--red);margin-top:auto}
.promo{display:flex;align-items:center;justify-content:center;gap:10px;background:linear-gradient(135deg,#c81e1e,#7f1d1d);border:2px solid var(--gold-light);border-radius:18px;padding:13px 16px;margin:18px 0 0;color:#fff;font-size:15px;font-weight:800;text-align:center;box-shadow:0 14px 28px -20px rgba(127,29,29,.8)}
.promo .gift{font-size:22px;line-height:1}
.note-support{font-size:10px;color:var(--muted);text-align:center;margin:10px 0 0;line-height:1.45}
.cta-wrap{padding:22px 16px 0}
.cta{position:relative;overflow:hidden;max-width:948px;margin:0 auto;background:linear-gradient(135deg,#2c1608,#7f1d1d 60%,#c81e1e);border-radius:26px;color:#fff;text-align:center;padding:28px 18px 30px;box-shadow:var(--shadow)}
.cta:before{content:'';position:absolute;right:-60px;top:-70px;width:220px;height:220px;border-radius:50%;background:radial-gradient(circle,rgba(255,214,107,.3),transparent 70%)}
.cta h2{font-family:Georgia,'Times New Roman','Noto Serif',serif;font-size:clamp(21px,3.4vw,27px);margin-bottom:6px;position:relative}
.cta p{font-size:13px;color:rgba(255,255,255,.85);margin-bottom:18px;position:relative}
.btn-main{display:inline-flex;align-items:center;justify-content:center;gap:9px;background:linear-gradient(135deg,#ffd66b,#f1b211);color:var(--brown);font-size:17px;font-weight:800;padding:15px 44px;border-radius:999px;box-shadow:0 16px 34px -14px rgba(255,214,107,.75);position:relative;z-index:1;transition:transform .12s,box-shadow .12s}
.btn-main:hover{transform:translateY(-1px);box-shadow:0 20px 38px -14px rgba(255,214,107,.85)}
.btn-main:active{transform:translateY(1px)}
.hint{margin-top:13px;font-size:12px;color:rgba(255,255,255,.75);position:relative}
footer{margin-top:24px;background:var(--brown);color:#f5e8d5;padding:20px 0;font-size:12px}
.frow{display:flex;flex-wrap:wrap;justify-content:space-between;gap:10px;align-items:center}
footer b{color:var(--gold-light)}
footer a{text-decoration:underline;text-underline-offset:3px}
.scroll-cue{position:fixed;left:50%;bottom:14px;transform:translateX(-50%);z-index:9;display:flex;align-items:center;justify-content:center;gap:8px;background:#c81e1e;color:#fff;border:2px solid var(--gold-light);border-radius:999px;padding:11px 18px;font-size:14px;font-weight:800;text-align:center;box-shadow:0 12px 30px rgba(0,0,0,.35);max-width:94vw;animation:cuePulse 1.6s ease-in-out infinite}
.scroll-cue .arr{display:inline-block;font-size:21px;line-height:1;animation:bob 1.1s ease-in-out infinite}
.scroll-cue.hide{display:none}
@keyframes cuePulse{0%,100%{box-shadow:0 12px 30px rgba(0,0,0,.35),0 0 0 0 rgba(255,214,107,.65)}50%{box-shadow:0 12px 30px rgba(0,0,0,.35),0 0 0 11px rgba(255,214,107,0)}}
@keyframes bob{0%,100%{transform:translateY(-2px)}50%{transform:translateY(4px)}}
@media(prefers-reduced-motion:reduce){*{animation:none!important;scroll-behavior:auto}}
a:focus-visible{outline:2px solid var(--gold-light);outline-offset:3px;border-radius:8px}
</style>
</head>
<body>
<header>
	<div class="wrap hrow">
		<img class="logo" src="/img/logo.webp" alt="Trà Hoa Sâm Võ Dũng">
		<div class="brand">
			<strong>Trà Hoa Sâm Võ Dũng</strong>
			<small>OCOP Trà Ôn &middot; Vườn Hoa Sâm</small>
		</div>
		<span class="wifibadge">WiFi: OCOP TRÀ ÔN - WIFI FREE</span>
	</div>
</header>

<div class="hero">
	<div class="wrap hero-grid">
		<div class="hero-copy">
			<span class="kicker">WiFi miễn phí &middot; Trà Ôn</span>
			<h1>Thảo dược Việt <em>nâng đỡ sức khỏe</em> mỗi ngày</h1>
			<p>Trà Hoa Nhân Sâm Bố Chính, Trà Gừng Đen &amp; Trà Cây Thuốc Dòi Tím &mdash; OCOP 3 sao Trà Ôn, Vườn Hoa Sâm Võ Dũng.</p>
			<div class="benefits">
				<span>Hỗ trợ mất ngủ</span>
				<span>Dạ dày / trào ngược</span>
				<span>Huyết áp</span>
				<span>Xương khớp</span>
				<span>Mỡ máu</span>
				<span>Ho / viêm họng</span>
				<span>Mát gan</span>
			</div>
			<div class="steps">
				<div class="step"><span class="num">1</span> Kéo xuống trang <span class="arr">&#8595;</span></div>
				<div class="step"><span class="num">2</span> Bấm <strong>KẾT NỐI WIFI</strong></div>
			</div>
		</div>
		<div class="hero-visual" aria-hidden="true">
			<div class="hv-ring"></div>
			<div class="hv-card hv-side hv-left"><img src="/img/p1.jpg" alt=""></div>
			<div class="hv-card hv-main"><span class="hv-badge">OCOP 3 sao</span><img src="/img/p2.jpg" alt=""></div>
			<div class="hv-card hv-side hv-right"><img src="/img/p3.jpg" alt=""></div>
		</div>
	</div>
</div>

<a href="#ketnoi" class="scroll-cue" id="scrollCue"><span class="arr">&#8595;</span> Kéo xuống để kết nối WiFi</a>

<section>
	<div class="wrap">
		<div class="grid">
]] .. cards .. [[
		</div>
		<div class="promo"><span class="gift">&#127873;</span> Khuyến mãi: Mua nhiều được tặng quà!</div>
		<p class="note-support">Thông tin công dụng mang tính tham khảo từ sản phẩm; đây là thảo dược hỗ trợ, không thay thế thuốc chữa bệnh.</p>
	</div>
</section>

<div class="cta-wrap">
	<div class="cta" id="ketnoi">
		<h2>Bấm nút bên dưới để kết nối WiFi</h2>
		<p>WiFi miễn phí OCOP TRÀ ÔN - WIFI FREE &mdash; bấm xong là dùng Internet được ngay</p>
		<a class="btn-main" href="/cgi-bin/auth?mac=]] .. mac .. [[">KẾT NỐI WIFI &rarr;</a>
		<div class="hint">]] .. hint .. [[</div>
	</div>
</div>

<footer>
	<div class="wrap frow">
		<div>Cần tư vấn sản phẩm? Hotline <b>0907 73 73 09</b> &middot; Cửa hàng OCOP xã Trà Ôn</div>
		<div><a href="https://vuonsamvodung.com/" target="_blank" rel="noopener">vuonsamvodung.com</a></div>
	</div>
</footer>
<script>
(function(){var c=document.getElementById('scrollCue'),t=document.getElementById('ketnoi');if(!c||!t)return;function u(){var r=t.getBoundingClientRect();if(r.top<window.innerHeight-70)c.className='scroll-cue hide';else c.className='scroll-cue'}window.addEventListener('scroll',u,{passive:true});u()})();
</script>
</body>
</html>
]])
