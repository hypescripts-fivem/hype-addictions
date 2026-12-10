const FREQUENCIES: Record<string, [number, number]> = {
    "1": [697, 1209], "2": [697, 1336], "3": [697, 1477],
    "4": [770, 1209], "5": [770, 1336], "6": [770, 1477],
    "7": [852, 1209], "8": [852, 1336], "9": [852, 1477],
    "*": [941, 1209], "0": [941, 1336], "#": [941, 1477],
};

let context: AudioContext | null = null;

export function playTapSound() {
    try {
        context ??= new AudioContext();
        if (context.state === "suspended") context.resume();

        const now = context.currentTime;
        const gain = context.createGain();
        gain.gain.setValueAtTime(0.0001, now);
        gain.gain.exponentialRampToValueAtTime(0.05, now + 0.004);
        gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.05);
        gain.connect(context.destination);

        const oscillator = context.createOscillator();
        oscillator.type = "triangle";
        oscillator.frequency.setValueAtTime(1800, now);
        oscillator.frequency.exponentialRampToValueAtTime(900, now + 0.04);
        oscillator.connect(gain);
        oscillator.start(now);
        oscillator.stop(now + 0.06);
    } catch {
    }
}

export function playKeyTone(key: string) {
    const pair = FREQUENCIES[key];
    if (!pair) return;

    try {
        context ??= new AudioContext();
        if (context.state === "suspended") context.resume();

        const now = context.currentTime;
        const gain = context.createGain();
        gain.gain.setValueAtTime(0, now);
        gain.gain.linearRampToValueAtTime(0.06, now + 0.01);
        gain.gain.setValueAtTime(0.06, now + 0.12);
        gain.gain.linearRampToValueAtTime(0, now + 0.15);
        gain.connect(context.destination);

        for (const frequency of pair) {
            const oscillator = context.createOscillator();
            oscillator.frequency.value = frequency;
            oscillator.connect(gain);
            oscillator.start(now);
            oscillator.stop(now + 0.16);
        }
    } catch {
    }
}
