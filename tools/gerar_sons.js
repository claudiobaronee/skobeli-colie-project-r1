// Gera todos os sons do jogo (assets/audio/*.wav), sintetizados do zero: não
// há gravação nem amostra de ninguém. Rodar: node tools/gerar_sons.js
// Para trocar um som, basta pôr outro .wav com o mesmo nome na pasta.
const fs = require("fs");
const path = require("path");
const OUT = path.join(__dirname, "..", "assets", "audio");
const SR = 32000;
const TAU = Math.PI * 2;

// Sorteio com semente, para o resultado ser sempre o mesmo.
let seed = 1;
const rnd = () => {
	seed = (seed * 1664525 + 1013904223) >>> 0;
	return seed / 4294967296;
};
const noise = () => rnd() * 2 - 1;
const buffer = (seconds) => new Float64Array(Math.round(seconds * SR));
const midi = (note) => 440 * Math.pow(2, (note - 69) / 12);

// Soma `source` em `target` a partir de `at` segundos; `wrap` dá a volta no
// fim (para os sons que tocam em laço não terem emenda).
function mix(target, source, at = 0, gain = 1, wrap = false) {
	const start = Math.round(at * SR);
	for (let i = 0; i < source.length; i++) {
		let index = start + i;
		if (wrap) index %= target.length;
		if (index < target.length) target[index] += source[i] * gain;
	}
	return target;
}

// Filtro de estado variável: "low", "band" ou "high"; `freq` pode ser função
// do tempo.
function filter(input, freq, q = 0.8, kind = "low") {
	const out = new Float64Array(input.length);
	let low = 0, band = 0;
	for (let i = 0; i < input.length; i++) {
		const cutoff = typeof freq === "function" ? freq(i / SR) : freq;
		const f = 2 * Math.sin(Math.PI * Math.min(cutoff, SR / 6.5) / SR);
		for (let pass = 0; pass < 2; pass++) {
			low += f * 0.5 * band;
			const high = input[i] - low - band / q;
			band += f * 0.5 * high;
			out[i] = kind === "low" ? low : kind === "band" ? band / q : high;
		}
	}
	return out;
}

const env = (t, attack, decay) => Math.min(t / attack, 1) * Math.exp(-Math.max(t - attack, 0) / decay);

// Ruído com envelope, filtrado.
function burst(seconds, freq, q, kind, attack, decay) {
	const raw = buffer(seconds).map(noise);
	return filter(raw, freq, q, kind).map((v, i) => v * env(i / SR, attack, decay));
}

// Soma de parciais que somem cada uma no seu tempo: sinos, moedas, metal,
// madeira. partials: [frequência, volume, decaimento].
function partials(seconds, list, attack = 0.002) {
	const out = buffer(seconds);
	for (const [freq, gain, decay] of list) {
		const phase = rnd() * TAU;
		for (let i = 0; i < out.length; i++) {
			const t = i / SR;
			out[i] += Math.sin(TAU * freq * t + phase) * gain * env(t, attack, decay);
		}
	}
	return out;
}

// Um tom que desliza de f0 a f1.
function sweep(seconds, f0, f1, attack, decay, shape = 1) {
	let phase = 0;
	return buffer(seconds).map((_, i) => {
		const t = i / SR;
		phase += TAU * (f1 + (f0 - f1) * Math.exp((-t / seconds) * 5 * shape)) / SR;
		return Math.sin(phase) * env(t, attack, decay);
	});
}

// Corda dedilhada (Karplus-Strong), para o alaúde.
function pluck(freq, seconds, damping = 0.996, bright = 0.5) {
	const out = buffer(seconds);
	const period = SR / freq - 0.5;
	const size = Math.floor(period);
	const fraction = period - size;
	let line = new Float64Array(size + 2);
	let last = 0;
	for (let i = 0; i < line.length; i++) {
		last += (noise() - last) * bright;
		line[i] = last;
	}
	const mean = line.reduce((a, b) => a + b, 0) / line.length;
	line = line.map((v) => v - mean);
	const history = new Float64Array(out.length + size + 2);
	for (let i = 0; i < history.length; i++) {
		if (i < size + 2) {
			history[i] = line[i];
			continue;
		}
		const a = history[i - size], b = history[i - size - 1];
		const c = i - size - 2 >= 0 ? history[i - size - 2] : b;
		const now = a * (1 - fraction) + b * fraction;
		const before = b * (1 - fraction) + c * fraction;
		history[i] = (now * 0.5 + before * 0.5) * damping;
	}
	for (let i = 0; i < out.length; i++) {
		const tail = Math.min((out.length - i) / (SR * 0.05), 1);
		out[i] = history[i] * tail * Math.min(i / 30, 1);
	}
	return out;
}

// Flauta: seno com harmônicos fracos, vibrato e um sopro.
function flute(freq, seconds) {
	const breath = filter(buffer(seconds).map(noise), freq * 2, 3, "band");
	let phase = 0;
	return buffer(seconds).map((_, i) => {
		const t = i / SR;
		const vibrato = 1 + 0.005 * Math.sin(TAU * 5.2 * t) * Math.min(t / 0.25, 1);
		phase += (TAU * freq * vibrato) / SR;
		const level = Math.min(t / 0.05, 1) * Math.min((seconds - t) / 0.07, 1);
		return (Math.sin(phase) + 0.22 * Math.sin(phase * 2) + 0.08 * Math.sin(phase * 3) + breath[i] * 0.1) * level;
	});
}

// Reverberação (Schroeder). Num laço, a cauda do fim entra no começo.
function reverb(input, amount, size = 1, feedback = 0.8, wrap = false) {
	const passes = wrap ? 2 : 1;
	const wet = new Float64Array(input.length);
	for (const ms of [29.7, 37.1, 41.1, 43.7]) {
		const line = new Float64Array(Math.round((ms * size * SR) / 1000));
		let at = 0, damp = 0;
		for (let pass = 0; pass < passes; pass++) {
			for (let i = 0; i < input.length; i++) {
				const value = line[at];
				damp += (value - damp) * 0.45;
				line[at] = input[i] + damp * feedback;
				at = (at + 1) % line.length;
				if (pass === passes - 1) wet[i] += value * 0.25;
			}
		}
	}
	let out = wet;
	for (const ms of [5, 1.7]) {
		const line = new Float64Array(Math.round((ms * SR) / 1000));
		const next = new Float64Array(out.length);
		let at = 0;
		for (let pass = 0; pass < passes; pass++) {
			for (let i = 0; i < out.length; i++) {
				const value = line[at];
				next[i] = value - 0.7 * out[i];
				line[at] = out[i] + 0.7 * next[i];
				at = (at + 1) % line.length;
			}
		}
		out = next;
	}
	return input.map((v, i) => v + out[i] * amount);
}

const layer = (seconds, ...parts) => {
	const out = buffer(seconds);
	for (const [source, at = 0, gain = 1] of parts) mix(out, source, at, gain);
	return out;
};

function save(name, data, peak = 0.8, loop = false) {
	let mean = 0;
	for (const v of data) mean += v / data.length;
	let top = 1e-9;
	for (const v of data) top = Math.max(top, Math.abs(v - mean));
	const wav = Buffer.alloc(44 + data.length * 2);
	wav.write("RIFF", 0);
	wav.writeUInt32LE(36 + data.length * 2, 4);
	wav.write("WAVEfmt ", 8);
	wav.writeUInt32LE(16, 16);
	wav.writeUInt16LE(1, 20);
	wav.writeUInt16LE(1, 22);
	wav.writeUInt32LE(SR, 24);
	wav.writeUInt32LE(SR * 2, 28);
	wav.writeUInt16LE(2, 32);
	wav.writeUInt16LE(16, 34);
	wav.write("data", 36);
	wav.writeUInt32LE(data.length * 2, 40);
	let energy = 0;
	for (let i = 0; i < data.length; i++) {
		// Um fim curtinho evita o estalo de quem não toca em laço.
		const fade = loop ? 1 : Math.min((data.length - 1 - i) / (SR * 0.01), 1);
		const value = ((data[i] - mean) / top) * peak * fade;
		if (!Number.isFinite(value)) throw new Error("amostra inválida em " + name);
		energy += value * value;
		wav.writeInt16LE(Math.round(value * 32767), 44 + i * 2);
	}
	fs.writeFileSync(path.join(OUT, name + ".wav"), wav);
	const seam = loop ? " emenda " + Math.abs((data[0] - data[data.length - 1]) / top).toFixed(3) : "";
	console.log(`${name.padEnd(18)} ${(data.length / SR).toFixed(2)}s rms ${Math.sqrt(energy / data.length).toFixed(3)}${seam}`);
}

const bell = (freq, seconds, decay) => partials(seconds, [
	[freq, 1, decay], [freq * 2.01, 0.6, decay * 0.6], [freq * 3.02, 0.35, decay * 0.4],
	[freq * 4.17, 0.25, decay * 0.25], [freq * 5.43, 0.15, decay * 0.15],
]);
const wood = (freq, decay = 0.05) => layer(0.3,
	[partials(0.3, [[freq, 1, decay], [freq * 2.3, 0.5, decay * 0.6], [freq * 3.9, 0.25, decay * 0.4]])],
	[burst(0.3, freq * 4, 1, "low", 0.001, 0.012), 0, 0.6]);
const plate = (freq, decay = 0.09) => partials(0.4, [
	[freq, 0.7, decay], [freq * 1.52, 0.6, decay * 0.8], [freq * 2.41, 0.5, decay * 0.6], [freq * 3.37, 0.3, decay * 0.4],
]);
const thump = (freq, decay) => sweep(0.5, freq * 2.2, freq, 0.003, decay, 3);

fs.mkdirSync(OUT, { recursive: true });

// --- Salão ---
save("prato_pronto", reverb(layer(1.3, [bell(1568, 1.3, 0.3)], [bell(1568, 1.1, 0.35), 0.13, 0.9]), 0.15));
save("moeda", layer(0.6, [partials(0.2, [[2350, 1, 0.03], [4120, 0.6, 0.02], [6300, 0.3, 0.015]])],
	[partials(0.5, [[3140, 1, 0.12], [5210, 0.5, 0.07], [7900, 0.25, 0.04]]), 0.06]));
save("pegar", layer(0.4, [plate(1450)], [wood(320), 0, 0.5]), 0.6);
save("servir", layer(0.5, [wood(210, 0.06)], [plate(1180, 0.12), 0.02, 0.6], [plate(1650, 0.06), 0.09, 0.3]), 0.7);
save("sentar", layer(0.6, [burst(0.35, (t) => 500 + 900 * t, 5, "band", 0.08, 0.1), 0, 0.9], [wood(140, 0.07), 0.25, 0.9]), 0.6);
save("anotar", layer(0.5, ...[0, 0.09, 0.16, 0.27, 0.34].map((at) => [burst(0.1, 3200 + rnd() * 1200, 1.5, "band", 0.015, 0.025), at, 0.6 + rnd() * 0.4])), 0.4);
const bubbles = (seconds, count, low, high) => {
	const out = buffer(seconds);
	for (let i = 0; i < count; i++) {
		const f = low + rnd() * (high - low);
		mix(out, sweep(0.09, f, f * 1.7, 0.006, 0.025, 0.4), rnd() * (seconds - 0.1), 0.3 + rnd() * 0.7);
	}
	return out;
};
const swish = (seconds, center, rate) => filter(buffer(seconds).map(noise), center, 0.9, "band")
	.map((v, i) => v * (0.25 + 0.75 * Math.pow(Math.abs(Math.sin(Math.PI * rate * (i / SR))), 2)) * Math.min(i / (SR * 0.05), 1));
save("lavar", layer(1.2, [swish(1.2, 1300, 3.3), 0, 0.5], [bubbles(1.2, 34, 350, 1100), 0, 0.5]), 0.6);
save("encher", layer(1, [filter(buffer(1).map(noise), (t) => 500 + 900 * t, 2, "band").map((v, i) => v * Math.min(i / 1500, 1)), 0, 0.6], [bubbles(1, 45, 250, 700), 0, 0.5]), 0.6);
save("esfregar", swish(0.7, 2300, 4.3), 0.5);
save("perfeito", layer(0.8, [bell(1047, 0.6, 0.13), 0, 0.7], [bell(1568, 0.7, 0.22), 0.07, 0.9]), 0.7);
save("combo", reverb(layer(1, ...[74, 77, 81, 86].map((n, i) => [pluck(midi(n), 0.8, 0.993, 0.8), i * 0.055, 1])), 0.2), 0.7);
save("combo_perdido", layer(0.8, [pluck(midi(62), 0.5, 0.985, 0.4)], [pluck(midi(56), 0.6, 0.985, 0.4), 0.14]), 0.5);
save("desistiu", layer(0.8, [burst(0.7, (t) => 1500 * Math.exp(-t * 4) + 200, 0.8, "low", 0.02, 0.16), 0, 1.4], [sweep(0.6, 420, 170, 0.02, 0.18), 0.02, 0.45]), 0.7);
save("chegou", layer(0.5, [wood(260, 0.05)], [wood(290, 0.05), 0.15, 0.8]), 0.5);
save("abrir_salao", reverb(layer(2.6, [bell(523, 2.4, 0.8)], [bell(659, 2, 0.8), 0.28, 0.9], [bell(784, 1.8, 0.9), 0.56, 0.9]), 0.3), 0.8);
save("fim_do_turno", reverb(layer(3, ...[62, 69, 74, 78, 81].map((n, i) => [pluck(midi(n), 2.4, 0.998, 0.6), i * 0.09, 1]), [bell(587, 2.2, 0.8), 0.45, 0.35]), 0.35), 0.8);
save("fechando", reverb(layer(2, [bell(440, 1.8, 0.7)], [bell(440, 1.5, 0.7), 0.4, 0.9]), 0.25), 0.7);
save("derramar", layer(0.6, [burst(0.5, 1800, 0.8, "band", 0.004, 0.09)], [bubbles(0.6, 12, 400, 1300), 0, 0.5]), 0.6);
save("dash", burst(0.35, (t) => 500 + 2600 * Math.sin(Math.min(t / 0.3, 1) * Math.PI), 1.2, "band", 0.06, 0.08), 0.5);
save("clique", wood(620, 0.02), 0.35);
for (let i = 1; i <= 3; i++) {
	save("passo_madeira_" + i, layer(0.25, [wood(120 + i * 14, 0.035)], [burst(0.1, 900, 0.7, "low", 0.002, 0.015), 0, 0.5]), 0.5);
	save("passo_terra_" + i, layer(0.25, [burst(0.2, 650 + i * 120, 0.7, "low", 0.008, 0.035)], [burst(0.12, 3000, 1, "band", 0.01, 0.02), 0.01, 0.25]), 0.4);
}

// --- Masmorra ---
const clang = (freq, decay) => partials(0.7, [[freq, 0.8, decay], [freq * 1.47, 0.7, decay * 0.8], [freq * 2.09, 0.6, decay * 0.6], [freq * 2.93, 0.5, decay * 0.45], [freq * 4.31, 0.3, decay * 0.3]], 0.001);
save("golpe", burst(0.3, (t) => 700 + 3200 * Math.sin(Math.min(t / 0.24, 1) * Math.PI), 1.6, "band", 0.05, 0.06), 0.5);
save("acertou", layer(0.5, [thump(85, 0.08)], [burst(0.2, 1500, 0.8, "low", 0.001, 0.03), 0, 1.1], [wood(480, 0.03), 0.01, 0.5]), 0.8);
for (let i = 1; i <= 2; i++) {
	save("rocha_" + i, layer(0.7, [thump(95 + i * 12, 0.05)], [burst(0.3, 2200, 0.8, "low", 0.001, 0.03), 0, 1.2], [clang(1350 + i * 160, 0.05), 0, 0.3],
		...[0.1, 0.17, 0.22, 0.31, 0.38].map((at) => [burst(0.1, 1200 + rnd() * 1800, 2, "band", 0.002, 0.014), at + rnd() * 0.03, 0.5 * rnd() + 0.2])), 0.7);
}
save("rocha_dura", layer(0.7, [clang(1180, 0.16)], [burst(0.1, 3000, 0.8, "low", 0.001, 0.012), 0, 0.8]), 0.6);
save("bloqueio", layer(0.7, [clang(620, 0.18)], [thump(110, 0.06), 0, 0.9]), 0.8);
save("dano", layer(0.6, [thump(70, 0.12)], [burst(0.3, 800, 0.8, "low", 0.002, 0.06), 0, 1.2], [sweep(0.4, 260, 120, 0.01, 0.09), 0, 0.5]), 0.85);
save("ossos", layer(0.9, ...Array.from({ length: 11 }, (_, i) => [wood(420 + rnd() * 700, 0.03), 0.03 + i * 0.05 + rnd() * 0.03, 1 - i * 0.07]), [burst(0.6, 900, 0.8, "low", 0.02, 0.13), 0, 0.7]), 0.7);
save("esquiva", burst(0.25, (t) => 1800 - 4000 * t, 1, "band", 0.02, 0.05), 0.4);
save("gelo", reverb(layer(0.9, ...[2093, 2637, 3136, 3951].map((f, i) => [partials(0.5, [[f, 1, 0.09], [f * 2.4, 0.3, 0.05]]), i * 0.035, 0.7]), [burst(0.4, 4200, 1, "band", 0.03, 0.09), 0, 0.5]), 0.25), 0.5);
save("flecha", layer(0.4, [pluck(130, 0.25, 0.96, 0.9)], [burst(0.35, (t) => 3500 - 5000 * t, 1.5, "band", 0.02, 0.07), 0.01, 0.8]), 0.6);
save("bau", reverb(layer(1.6, [burst(0.5, (t) => 380 + 500 * t, 9, "band", 0.1, 0.18), 0, 1], [wood(130, 0.09), 0.42, 1], ...[69, 74, 78, 81].map((n, i) => [bell(midi(n + 12), 0.9, 0.22), 0.5 + i * 0.08, 0.45])), 0.25), 0.75);
save("item", layer(0.4, [partials(0.2, [[880, 1, 0.05], [1760, 0.3, 0.03]])], [partials(0.3, [[1319, 1, 0.08], [2638, 0.3, 0.04]]), 0.06]), 0.5);
save("achado", reverb(layer(1.8, ...[62, 69, 74, 77, 81, 86].map((n, i) => [pluck(midi(n), 1.3, 0.997, 0.7), i * 0.07, 1])), 0.4), 0.7);
save("sala", reverb(layer(1.6, [thump(60, 0.25)], ...Array.from({ length: 9 }, () => [burst(0.15, 700 + rnd() * 1300, 1.5, "band", 0.003, 0.03), 0.05 + rnd() * 0.5, 0.6])), 0.45, 1.6), 0.7);
save("desmaiou", reverb(layer(2, [thump(55, 0.3)], ...[62, 57, 53, 50].map((n, i) => [pluck(midi(n), 1.4, 0.997, 0.4), 0.1 + i * 0.2, 0.9])), 0.45), 0.75);
save("tocha", layer(0.9, [burst(0.8, (t) => 400 + 1800 * Math.exp(-t * 5), 0.8, "low", 0.05, 0.2)], ...Array.from({ length: 8 }, () => [burst(0.04, 3500, 1, "band", 0.001, 0.006), 0.15 + rnd() * 0.6, 0.5])), 0.6);

// --- Ambiente e música (em laço) ---

// Burburinho: várias "vozes" de ruído em faixas de vogal, com ritmo de sílaba.
{
	const seconds = 12;
	const out = buffer(seconds);
	for (let voice = 0; voice < 9; voice++) {
		const pitch = 95 + rnd() * 110;
		let at = rnd() * 2;
		while (at < seconds + 1) {
			const phrase = 3 + Math.floor(rnd() * 7);
			for (let s = 0; s < phrase; s++) {
				const length = 0.1 + rnd() * 0.12;
				const tone = pitch * (1 + (rnd() - 0.5) * 0.25);
				let phase = 0;
				const raw = buffer(length).map((_, i) => {
					phase += tone / SR;
					return ((phase % 1) * 2 - 1) * Math.sin((Math.PI * i) / (length * SR)) + noise() * 0.05;
				});
				const vowel = [[600, 1000], [400, 1900], [350, 800], [500, 1500]][Math.floor(rnd() * 4)];
				mix(out, filter(raw, vowel[0], 4, "band"), at, 0.8, true);
				mix(out, filter(raw, vowel[1], 5, "band"), at, 0.35, true);
				at += length * (0.9 + rnd() * 0.3);
			}
			at += 0.5 + rnd() * 2.2;
		}
	}
	// Filtra duas voltas e guarda a segunda, para o laço não ter emenda.
	const wet = reverb(out, 0.9, 1.4, 0.8, true);
	const twice = new Float64Array(wet.length * 2);
	twice.set(wet);
	twice.set(wet, wet.length);
	save("burburinho", filter(twice, 1400, 0.7, "low").slice(wet.length), 0.6, true);
}

// A música da taverna: uma jiga em ré dórico, 6/8, com alaúde, flauta e bumbo.
{
	const A = [
		[69, 0, 67, 65, 0, 62], [64, 0, 65, 67, 0, 64], [65, 0, 67, 69, 0, 74], [72, 0, 69, 69, 0, 0],
		[69, 0, 72, 77, 0, 76], [74, 0, 72, 67, 0, 69], [65, 67, 65, 64, 0, 61], [62, 0, 0, 62, 0, 0],
	];
	const B = [
		[74, 0, 74, 74, 76, 77], [76, 0, 72, 72, 0, 0], [72, 0, 72, 72, 74, 76], [76, 0, 73, 69, 0, 0],
		[74, 0, 76, 77, 0, 74], [76, 0, 74, 72, 0, 67], [69, 71, 72, 69, 0, 64], [62, 0, 0, 0, 0, 0],
	];
	const chord = { Dm: [38, 57, 62, 65], C: [36, 55, 60, 64], F: [41, 57, 60, 65], Am: [45, 57, 60, 64], A: [45, 57, 61, 64] };
	const chordsA = ["Dm", "C", "Dm", "Am", "F", "C", "A", "Dm"];
	const chordsB = ["Dm", "C", "F", "A", "Dm", "C", "Am", "Dm"];
	const eighth = 60 / 92 / 3;
	const bars = [];
	[[A, chordsA, false], [A, chordsA, true], [B, chordsB, false], [B, chordsB, true]].forEach(([melody, chords, withFlute]) =>
		melody.forEach((notes, i) => bars.push([notes, chord[chords[i]], withFlute])));
	const lute = buffer(bars.length * 6 * eighth);
	const pipe = buffer(bars.length * 6 * eighth);
	const drum = buffer(bars.length * 6 * eighth);
	bars.forEach(([notes, harmony, withFlute], bar) => {
		const start = bar * 6 * eighth;
		notes.forEach((note, step) => {
			if (!note) return;
			let held = 1;
			while (step + held < 6 && !notes[step + held]) held++;
			const at = start + step * eighth + rnd() * 0.008;
			mix(lute, pluck(midi(note), Math.min(held * eighth + 0.5, 1.6), 0.996, 0.6), at, step % 3 === 0 ? 1 : 0.8, true);
			if (withFlute) mix(pipe, flute(midi(note + 12), held * eighth * 0.95), at, 0.16, true);
		});
		mix(lute, pluck(midi(harmony[0]), 1.2, 0.997, 0.35), start, 0.9, true);
		mix(lute, pluck(midi(harmony[0] + 7), 0.8, 0.996, 0.3), start + 3 * eighth, 0.55, true);
		for (const step of [2, 3, 5])
			harmony.slice(1).forEach((note, i) => mix(lute, pluck(midi(note), 0.5, 0.99, 0.35), start + step * eighth + i * 0.012, 0.26, true));
		mix(drum, thump(62, 0.09), start, 0.55, true);
		mix(drum, thump(80, 0.05), start + 3 * eighth, 0.3, true);
		mix(drum, burst(0.08, 2500, 1, "band", 0.002, 0.015), start + 5 * eighth, 0.18, true);
	});
	const song = lute.map((v, i) => v + pipe[i] + drum[i]);
	// Achata os picos das cordas, para a música encher sem estourar.
	const wet = reverb(song, 0.22, 1.1, 0.78, true);
	const top = wet.reduce((most, v) => Math.max(most, Math.abs(v)), 0);
	save("musica_taverna", wet.map((v) => Math.tanh((v / top) * 2.4)), 0.75, true);
}

// A masmorra: um bordão grave, vento, pingos com eco e umas notas soltas.
{
	const seconds = 40;
	const out = buffer(seconds);
	const whole = (freq) => Math.round(freq * seconds) / seconds;
	for (const [freq, gain, rate] of [[73.42, 0.5, 2], [73.8, 0.4, 3], [110, 0.25, 1], [146.8, 0.13, 4], [174.6, 0.07, 3]]) {
		const f = whole(freq);
		for (let i = 0; i < out.length; i++) {
			const t = i / SR;
			out[i] += Math.sin(TAU * f * t) * gain * 0.35 * (0.65 + 0.35 * Math.sin((TAU * rate * t) / seconds));
		}
	}
	// O vento: a ponta que sobra do ruído entra por cima do começo.
	const over = 3;
	const wind = filter(buffer(seconds + over).map(noise), (t) => 380 + 200 * Math.sin((TAU * 3 * t) / seconds), 2.5, "band");
	for (let i = 0; i < out.length; i++) {
		const blend = Math.min(i / (over * SR), 1);
		const value = wind[i] * Math.sqrt(blend) + (i < over * SR ? wind[out.length + i] * Math.sqrt(1 - blend) : 0);
		out[i] += value * 0.13 * (0.6 + 0.4 * Math.sin((TAU * 2 * (i / SR)) / seconds));
	}
	for (let i = 0; i < 13; i++) {
		const f = 900 + rnd() * 900;
		mix(out, sweep(0.12, f, f * 1.5, 0.002, 0.025, 0.5), rnd() * seconds, 0.12 + rnd() * 0.14, true);
	}
	for (const [at, note] of [[2, 62], [4.5, 65], [9, 57], [14, 69], [16, 68], [22, 62], [24.5, 60], [30, 53], [34, 64], [35.5, 65]])
		mix(out, pluck(midi(note), 3, 0.9985, 0.3), at, 0.45, true);
	save("musica_masmorra", reverb(out, 0.7, 2.2, 0.86, true), 0.7, true);
}

// --- Floresta e rio (no fim, para não mudar o sorteio dos outros) ---
for (let i = 1; i <= 2; i++)
	save("machado_" + i, layer(0.5, [wood(210 + i * 30, 0.06), 0, 1.2], [thump(90, 0.05)], [burst(0.15, 2400, 0.8, "low", 0.001, 0.015), 0, 0.8]), 0.7);
save("arvore_racha", layer(1.2, ...Array.from({ length: 14 }, (_, i) => [wood(260 + rnd() * 500, 0.025), 0.02 + i * 0.07 + rnd() * 0.04, 0.4 + rnd() * 0.6]), [burst(1.1, 700, 1, "band", 0.4, 0.3), 0, 0.5]), 0.6);
save("arvore", layer(1.5, [thump(48, 0.22), 0, 1.3], [burst(1.2, 1800, 0.7, "low", 0.02, 0.28), 0, 0.9], ...Array.from({ length: 10 }, () => [wood(300 + rnd() * 600, 0.02), 0.04 + rnd() * 0.5, 0.4])), 0.8);
save("arco", layer(0.7, ...Array.from({ length: 9 }, (_, i) => [wood(170 + i * 9, 0.014), 0.04 + i * 0.065, 0.35 + i * 0.04])), 0.35);
save("flecha_fincada", layer(0.35, [wood(340, 0.03)], [partials(0.3, [[62, 0.7, 0.08], [94, 0.4, 0.06]]), 0.01]), 0.5);
save("agua", layer(0.8, [burst(0.6, (t) => 2600 - 2600 * t, 0.8, "low", 0.008, 0.12)], ...Array.from({ length: 6 }, () => [sweep(0.12, 500 + rnd() * 500, 1100 + rnd() * 700, 0.005, 0.03), 0.08 + rnd() * 0.3, 0.35])), 0.55);
save("fisgou", layer(0.4, [partials(0.3, [[1175, 1, 0.06], [2350, 0.3, 0.03]])], [partials(0.3, [[1568, 1, 0.09], [3136, 0.3, 0.04]]), 0.08]), 0.55);

// --- Arcos e cajados ---
save("magia_fogo", layer(0.9, [burst(0.8, (t) => 400 + 1800 * Math.min(t * 5, 1), 0.7, "low", 0.05, 0.2)], [sweep(0.5, 90, 240, 0.02, 0.14), 0, 0.7], [burst(0.7, 1500, 1.2, "band", 0.03, 0.12), 0.03, 0.5]), 0.6);
save("explosao", reverb(layer(1.8, [thump(38, 0.4), 0, 1.6], [burst(1.6, (t) => 2600 * Math.exp(-t * 4) + 180, 0.7, "low", 0.004, 0.34), 0, 1.3], ...Array.from({ length: 14 }, () => [burst(0.05, 1800 + rnd() * 2600, 2, "band", 0.001, 0.008), 0.15 + rnd() * 1, 0.25 + rnd() * 0.3])), 0.25), 0.85);
save("magia_gelo", reverb(layer(0.8, [burst(0.5, (t) => 6500 - 5000 * t, 1.4, "band", 0.01, 0.12), 0, 0.7], ...[96, 100, 103, 108].map((note, i) => [bell(midi(note), 0.5, 0.12), i * 0.03, 0.35])), 0.25), 0.5);
save("gelo_quebra", layer(0.8, [burst(0.2, 5200, 0.8, "high", 0.001, 0.025)], ...Array.from({ length: 12 }, () => [partials(0.3, [[2200 + rnd() * 3600, 1, 0.03 + rnd() * 0.05]]), rnd() * 0.28, 0.2 + rnd() * 0.3])), 0.5);
save("magia_trovao", reverb(layer(1.9, [burst(0.12, 5000, 0.7, "high", 0.0005, 0.02), 0, 1.4], ...Array.from({ length: 7 }, (_, i) => [burst(0.08, 2600 + rnd() * 2600, 0.8, "band", 0.0005, 0.012), 0.02 + i * 0.03 + rnd() * 0.02, 0.8]), [burst(1.7, (t) => 900 * Math.exp(-t * 2) + 90, 0.8, "low", 0.01, 0.45), 0.03, 1.2], [thump(42, 0.35), 0.02, 1]), 0.3, 1.6), 0.8);
save("magia_lua", reverb(layer(1.8, ...[69, 76, 81, 85].map((note, i) => [bell(midi(note), 1.5, 0.4), i * 0.07, 0.4]), [flute(midi(69), 1), 0, 0.25]), 0.5, 1.8, 0.85), 0.5);
save("lua_acerta", reverb(layer(1, [bell(midi(88), 0.8, 0.2)], [bell(midi(93), 0.8, 0.2), 0.05, 0.6], [thump(120, 0.05), 0, 0.5]), 0.35), 0.45);
save("sem_mana", layer(0.4, [partials(0.3, [[196, 1, 0.07], [392, 0.3, 0.04]])], [partials(0.3, [[165, 1, 0.09]]), 0.1]), 0.4);
