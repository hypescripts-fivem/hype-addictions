let context: AudioContext | null = null;
let gain: GainNode | null = null;
let oscillators: OscillatorNode[] = [];
let timer: ReturnType<typeof setInterval> | null = null;

function setup(frequencies: number[]) {
    context = new AudioContext();
    gain = context.createGain();
    gain.gain.value = 0;
    gain.connect(context.destination);

    oscillators = frequencies.map((frequency) => {
        const oscillator = context!.createOscillator();
        oscillator.frequency.value = frequency;
        oscillator.connect(gain!);
        oscillator.start();
        return oscillator;
    });
}

function pulse(on: number, off: number, level: number) {
    if (!context || !gain) return;
    const start = context.currentTime + off;
    gain.gain.setValueAtTime(0, start);
    gain.gain.linearRampToValueAtTime(level, start + 0.03);
    gain.gain.setValueAtTime(level, start + on - 0.03);
    gain.gain.linearRampToValueAtTime(0, start + on);
}

export function startRingback() {
    stopRingback();
    try {
        setup([440, 480]);
        const ring = () => pulse(2, 0, 0.05);
        ring();
        timer = setInterval(ring, 6000);
    } catch {
        stopRingback();
    }
}

export function startRingtone() {
    stopRingback();
    try {
        setup([1000, 1250]);
        const ring = () => {
            pulse(0.4, 0, 0.07);
            pulse(0.4, 0.55, 0.07);
        };
        ring();
        timer = setInterval(ring, 3000);
    } catch {
        stopRingback();
    }
}

export function stopRingback() {
    if (timer) clearInterval(timer);
    timer = null;
    for (const oscillator of oscillators) {
        try { oscillator.stop(); } catch {  }
    }
    oscillators = [];
    context?.close().catch(() => undefined);
    context = null;
    gain = null;
}
