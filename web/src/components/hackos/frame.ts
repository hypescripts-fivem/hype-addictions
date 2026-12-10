export type Tone = "out" | "dim" | "cmd" | "ok" | "err" | "warn" | "info" | "accent" | "head" | "pin";

export interface FrameLine {
    t: string;
    c?: Tone;
    p?: string;
}

export interface FrameDevice {
    serial: string;
    slot: number;
    status: "locked" | "cooldown" | "unlocked";
    cooldown?: string;
    lives?: number;
    pin?: string;
}

export interface FrameGame {
    stage: number;
    stages: number;
    key: string;
    lives: number;
    maxLives: number;
    left: number;
    duration: number;
    state: "play" | "hit" | "miss" | "decrypt" | "fail";
    fx: number;
}

export interface HackOsFrame {
    v: 1;
    seq: number;
    phase: "boot" | "desktop";
    user: string;
    host: string;
    officer: string;
    station: string;
    boot: FrameLine[];
    bootProgress: number;
    lines: FrameLine[];
    prompt: string;
    input: string;
    cursor: number;
    device?: FrameDevice;
    devices: number;
    game?: FrameGame;
}

const list = <T>(value: unknown): T[] => (Array.isArray(value) ? value : []);
const str = (value: unknown, fallback = ""): string => (typeof value === "string" ? value : fallback);
const num = (value: unknown, fallback = 0): number => (typeof value === "number" && Number.isFinite(value) ? value : fallback);

function lines(value: unknown): FrameLine[] {
    return list<FrameLine>(value)
        .filter((line) => line && typeof line === "object")
        .map((line) => ({ t: str(line.t), c: line.c, p: typeof line.p === "string" ? line.p : undefined }));
}

export function normalizeFrame(raw: unknown): HackOsFrame | null {
    let value = raw;
    if (typeof value === "string") {
        try {
            value = JSON.parse(value);
        } catch {
            return null;
        }
    }
    if (!value || typeof value !== "object") return null;
    const f = value as Record<string, any>;

    const device = f.device && typeof f.device === "object" && typeof f.device.serial === "string" ? f.device as FrameDevice : undefined;
    const game = f.game && typeof f.game === "object" && typeof f.game.key === "string"
        ? {
            stage: num(f.game.stage), stages: Math.max(1, num(f.game.stages, 1)), key: str(f.game.key),
            lives: num(f.game.lives), maxLives: Math.max(1, num(f.game.maxLives, 1)),
            left: num(f.game.left), duration: Math.max(1, num(f.game.duration, 1)),
            state: str(f.game.state, "play") as FrameGame["state"], fx: num(f.game.fx),
        }
        : undefined;

    return {
        v: 1,
        seq: num(f.seq),
        phase: f.phase === "boot" ? "boot" : "desktop",
        user: str(f.user, "officer"),
        host: str(f.host, "hq"),
        officer: str(f.officer),
        station: str(f.station),
        boot: lines(f.boot),
        bootProgress: num(f.bootProgress),
        lines: lines(f.lines),
        prompt: str(f.prompt),
        input: str(f.input),
        cursor: num(f.cursor),
        device,
        devices: num(f.devices),
        game,
    };
}
