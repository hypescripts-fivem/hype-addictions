import { defineStore } from "pinia";
import { computed, ref, shallowRef, watch } from "vue";
import { asList, fetchNui, isNative, onNuiMessage, type NuiResponse } from "@/utils/nui";
import { useAppStore } from "@/stores/app";
import type { FrameDevice, FrameGame, FrameLine, HackOsFrame, Tone } from "@/components/hackos/frame";

interface SeizedPhone {
    slot: number;
    serial: string;
    cooldown: number;
}

interface Phone {
    slot: number;
    serial: string;
    until: number;
}

interface StartResult {
    lives: number;
    stages: number;
    stageSeconds: number[];
}

interface FinishResult {
    cracked: boolean;
    pin?: string;
    cooldown?: number;
}

interface Game {
    stage: number;
    stages: number;
    seconds: number[];
    lives: number;
    maxLives: number;
    key: string;
    endsAt: number;
    duration: number;
    frozenLeft: number;
    state: FrameGame["state"];
    fx: number;
}

const MAX_LINES = 60;
const FRAME_MS = 33;
const MODEL = "HYPE Burner";
const PIN_LENGTH = 4;
const OS_NAME = "HYPE OS 4.2.1 LTS (forensics)";

const COMMANDS: { name: string; args?: string; help: string; aliases?: string[] }[] = [
    { name: "help", help: "show this list" },
    { name: "devices", help: "list seized phones on the USB bus", aliases: ["lsusb"] },
    { name: "connect", args: "<serial>", help: "attach to a seized phone (Tab completes)" },
    { name: "disconnect", help: "detach the current phone" },
    { name: "info", help: "details of the attached phone" },
    { name: "crack", help: "start the PIN bypass on the attached phone", aliases: ["bruteforce", "pincrack"] },
    { name: "clear", help: "clear the screen (Ctrl+L)" },
    { name: "history", help: "show typed commands" },
    { name: "whoami", help: "print the logged-in officer" },
    { name: "date", help: "print the system date" },
    { name: "neofetch", help: "system information" },
    { name: "echo", args: "<text>", help: "print text" },
    { name: "exit", help: "log out of the workstation", aliases: ["logout", "shutdown"] },
];

const HIDDEN = ["ls", "cd", "sudo", "uname", "pwd"];
const ALL_NAMES = [...COMMANDS.flatMap((c) => [c.name, ...(c.aliases ?? [])]), ...HIDDEN].sort();

const HEX = "0123456789ABCDEF";

const mockPhones: Phone[] = [
    { slot: 3, serial: "HX7KQ2M9AD", until: 0 },
    { slot: 7, serial: "HQ4P8ZN2TT", until: Date.now() + 180_000 },
];
const toWire = (phones: Phone[]): SeizedPhone[] => phones.map((p) => ({ slot: p.slot, serial: p.serial, cooldown: Math.max(0, Math.ceil((p.until - Date.now()) / 1000)) }));

const sleep = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));

function randomHex(length: number, mixedCase: boolean): string {
    let out = "";
    for (let i = 0; i < length; i++) {
        const char = HEX[Math.floor(Math.random() * 16)];
        out += mixedCase && Math.random() < 0.5 ? char.toLowerCase() : char;
    }
    return out;
}

function makeKey(stage: number): string {
    if (stage <= 1) return `${randomHex(4, false)}-${randomHex(4, false)}`;
    if (stage === 2) return `${randomHex(4, true)}-${randomHex(4, true)}`;
    return `${randomHex(5, true)}-${randomHex(5, true)}`;
}

const normalizeKey = (value: string) => value.replace(/[\s-]/g, "").toUpperCase();

function bar(fraction: number, width = 24): string {
    const filled = Math.round(Math.max(0, Math.min(1, fraction)) * width);
    return `[${"#".repeat(filled)}${"-".repeat(width - filled)}]`;
}

function formatLeft(ms: number): string {
    const seconds = Math.max(0, Math.ceil(ms / 1000));
    if (seconds >= 60) return `${Math.ceil(seconds / 60)}m`;
    return `${seconds}s`;
}

function formatDate(date = new Date()): string {
    const day = date.toLocaleDateString("en-US", { weekday: "short" });
    const month = date.toLocaleDateString("en-US", { month: "short" });
    const pad = (n: number) => String(n).padStart(2, "0");
    return `${day} ${month} ${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}:${pad(date.getSeconds())} ${date.getFullYear()}`;
}

const TITLES = new Set(["ofc", "officer", "sgt", "sergeant", "lt", "cpt", "capt", "det", "cadet", "chief", "dep", "deputy", "trooper", "agent"]);

function handleOf(officer: string): string {
    const words = officer.toLowerCase().split(/\s+/).map((w) => w.replace(/[^a-z0-9]/g, "")).filter(Boolean);
    const word = words.find((w) => !TITLES.has(w)) ?? "";
    return word.slice(0, 12) || "officer";
}

function hostOf(station: string): string {
    const word = station.toLowerCase().split(/\s+/).map((w) => w.replace(/[^a-z0-9]/g, "")).find(Boolean) ?? "";
    return word.slice(0, 12) || "hq";
}

function commonPrefix(words: string[]): string {
    if (!words.length) return "";
    let prefix = words[0];
    for (const word of words) {
        while (!word.toLowerCase().startsWith(prefix.toLowerCase())) prefix = prefix.slice(0, -1);
    }
    return prefix;
}

export const useHackOsStore = defineStore("hackos", () => {
    const app = useAppStore();

    const active = ref(false);
    const phase = ref<"boot" | "desktop">("boot");
    const officer = ref("");
    const station = ref("");
    const user = ref("officer");
    const host = ref("hq");
    const labels = ref({ hint: "Type to use the terminal", leave: "Leave the computer" });

    const bootLines = ref<FrameLine[]>([]);
    const bootProgress = ref(0);
    const lines = ref<FrameLine[]>([]);
    const input = ref("");
    const cursor = ref(0);
    const busy = ref(false);
    const history = ref<string[]>([]);
    let historyIndex = -1;
    let draft = "";

    const phones = ref<Phone[]>([]);
    const device = ref<{ slot: number; serial: string; lives?: number; pin?: string } | null>(null);
    const game = ref<Game | null>(null);
    const tick = ref(0);

    let job = 0;
    let starting = false;
    let stageTimer: ReturnType<typeof setTimeout> | null = null;
    let tickTimer: ReturnType<typeof setInterval> | null = null;
    let seq = 0;

    function print(t: string, c?: Tone, p?: string): FrameLine {
        const line: FrameLine = { t };
        if (c && c !== "out") line.c = c;
        if (p !== undefined) line.p = p;
        lines.value.push(line);
        if (lines.value.length > MAX_LINES) lines.value.splice(0, lines.value.length - MAX_LINES);
        return lines.value[lines.value.length - 1];
    }

    const alive = (id: number) => id === job && active.value;

    async function progress(label: string, ms: number, id: number, tone: Tone = "info"): Promise<boolean> {
        const line = print(`${label} ${bar(0)}   0%`, tone);
        const steps = 14;
        for (let i = 1; i <= steps; i++) {
            await sleep(ms / steps);
            if (!alive(id)) return false;
            const fraction = i / steps;
            line.t = `${label} ${bar(fraction)} ${String(Math.round(fraction * 100)).padStart(3)}%`;
        }
        return true;
    }

    function setPhones(list: unknown) {
        phones.value = asList<SeizedPhone>(list)
            .filter((p) => p && typeof p.serial === "string")
            .map((p) => ({ slot: Number(p.slot) || 0, serial: p.serial, until: Number(p.cooldown) > 0 ? Date.now() + Number(p.cooldown) * 1000 : 0 }));
        if (device.value && !game.value && !phones.value.some((p) => p.serial === device.value?.serial)) {
            print(`[!] ${device.value.serial} is no longer on the bus — detached.`, "warn");
            device.value = null;
        }
    }

    const phoneOf = (serial: string) => phones.value.find((p) => p.serial === serial);
    const cooldownLeft = (phone?: Phone) => (phone ? Math.max(0, phone.until - Date.now()) : 0);

    async function refreshPhones(): Promise<boolean> {
        const response = await fetchNui<{ phones: SeizedPhone[] }>("hackos:refresh", {}, { phones: toWire(mockPhones) });
        if (!response.success) return false;
        setPhones(response.data?.phones);
        return true;
    }

    const promptText = computed(() => {
        const path = device.value ? `~/${device.value.serial}` : "~";
        return `${user.value}@${host.value}:${path}$`;
    });

    function setInput(value: string, at = value.length) {
        input.value = value;
        cursor.value = Math.max(0, Math.min(value.length, at));
    }

    const frame = computed<HackOsFrame>(() => {
        void tick.value;
        const phone = device.value ? phoneOf(device.value.serial) : undefined;
        const left = cooldownLeft(phone);
        let frameDevice: FrameDevice | undefined;
        if (device.value) {
            frameDevice = {
                serial: device.value.serial,
                slot: device.value.slot,
                status: device.value.pin && !device.value.pin.includes("_") ? "unlocked" : left > 0 ? "cooldown" : "locked",
            };
            if (left > 0) frameDevice.cooldown = formatLeft(left);
            if (device.value.lives) frameDevice.lives = device.value.lives;
            if (device.value.pin) frameDevice.pin = device.value.pin;
        }

        const g = game.value;
        const takingInput = !busy.value || g?.state === "play";
        return {
            v: 1,
            seq: 0,
            phase: phase.value,
            user: user.value,
            host: host.value,
            officer: officer.value,
            station: station.value,
            boot: phase.value === "boot" ? bootLines.value.map((l) => ({ ...l })) : [],
            bootProgress: bootProgress.value,
            lines: lines.value.map((l) => ({ ...l })),
            prompt: takingInput ? (g ? "bypass>" : promptText.value) : "",
            input: takingInput ? input.value : "",
            cursor: cursor.value,
            device: frameDevice,
            devices: phones.value.length,
            game: g
                ? { stage: g.stage, stages: g.stages, key: g.key, lives: g.lives, maxLives: g.maxLives, left: 0, duration: g.duration, state: g.state, fx: g.fx }
                : undefined,
        };
    });

    const sent = shallowRef<HackOsFrame | null>(null);
    let frameTimer: ReturnType<typeof setTimeout> | null = null;
    let lastSent = 0;

    function flush() {
        frameTimer = null;
        if (!active.value) return;
        lastSent = Date.now();
        const out: HackOsFrame = { ...frame.value, seq: ++seq };
        const g = game.value;
        if (out.game && g) out.game = { ...out.game, left: Math.round(g.state === "play" ? Math.max(0, g.endsAt - Date.now()) : g.frozenLeft) };
        sent.value = out;
        if (isNative) fetchNui("hackos:frame", out);
    }

    function schedule() {
        if (!active.value || frameTimer) return;
        frameTimer = setTimeout(flush, Math.max(0, FRAME_MS - (Date.now() - lastSent)));
    }

    watch(frame, schedule);

    function reset() {
        job++;
        active.value = false;
        if (stageTimer) clearTimeout(stageTimer);
        if (tickTimer) clearInterval(tickTimer);
        if (frameTimer) clearTimeout(frameTimer);
        stageTimer = tickTimer = frameTimer = null;
        starting = false;
        phase.value = "boot";
        bootLines.value = [];
        bootProgress.value = 0;
        lines.value = [];
        setInput("");
        busy.value = false;
        history.value = [];
        historyIndex = -1;
        device.value = null;
        game.value = null;
        sent.value = null;
    }

    function open(payload: any) {
        reset();
        officer.value = typeof payload?.officer === "string" ? payload.officer : "";
        station.value = typeof payload?.station === "string" && payload.station ? payload.station : "Police Forensics";
        user.value = handleOf(officer.value);
        host.value = hostOf(station.value);
        if (payload?.labels && typeof payload.labels === "object") labels.value = { ...labels.value, ...payload.labels };
        setPhones(payload?.phones);
        active.value = true;
        app.open("hackos");
        tickTimer = setInterval(() => tick.value++, 1000);
        schedule();
        boot(job);
    }

    function close() {
        reset();
        if (app.view === "hackos") app.open("none");
    }

    function exit() {
        if (!active.value) return;
        close();
        fetchNui("hackos:exit", {}, {});
        if (!isNative) setTimeout(() => open({ officer: "John Smith", station: "MRPD Forensics", phones: toWire(mockPhones) }), 1200);
    }

    async function boot(id: number) {
        const add = (t: string, c?: Tone) => bootLines.value.push(c ? { t, c } : { t });
        const steps: [number, string, Tone?][] = [
            [0, "[    0.000000] Linux version 6.8.12-hype (build@hype-os) (gcc 13.2.0) #1 SMP PREEMPT_DYNAMIC"],
            [60, "[    0.000000] Command line: BOOT_IMAGE=/vmlinuz-6.8.12-hype root=/dev/mapper/vg0-root ro quiet"],
            [90, "[    0.104213] smpboot: CPU0: 8 cores @ 3.60GHz"],
            [80, "[    0.162870] Memory: 32768M available"],
            [120, "[    0.214331] xhci_hcd 0000:00:14.0: xHCI host controller ready"],
            ...phones.value.map((p, i): [number, string, Tone?] => [90, `[    0.${31 + i * 7}8213] usb 1-${i + 1}: forensic bridge attached, SerialNumber: ${p.serial}`]),
            [140, "[    0.612004] EXT4-fs (dm-1): mounted filesystem /evidence (encrypted, ro)"],
            [130, "[  OK  ] Started forensic-agent.service - HYPE Forensic Agent."],
            [120, `[  OK  ] Reached target network-online.target - ${host.value}-secure-lan.`],
            [130, "[  OK  ] Started badge-auth.service - Officer Badge Verification."],
        ];
        for (let i = 0; i < steps.length; i++) {
            const [delay, text, tone] = steps[i];
            if (delay) await sleep(delay);
            if (!alive(id)) return;
            add(text, tone);
            bootProgress.value = (i + 1) / (steps.length + 1);
        }
        await sleep(160);
        if (!alive(id)) return;
        bootProgress.value = 1;
        await sleep(650);
        if (!alive(id)) return;

        phase.value = "desktop";
        bootLines.value = [];
        print(`Last login: ${formatDate(new Date(Date.now() - 3_600_000 * 7))} on tty1`, "dim");
        const count = phones.value.length;
        print(count ? `${count} seized device${count === 1 ? "" : "s"} on the USB bus. Run \`devices\` to list them.` : "No seized devices attached.", count ? "info" : "dim");
        print("Type `help` for commands. Esc leaves the computer.", "dim");
        print("");
    }

    function submit() {
        const text = input.value;
        print(text, "cmd", promptText.value);
        setInput("");
        historyIndex = -1;
        const trimmed = text.trim();
        if (!trimmed) return;
        if (history.value[history.value.length - 1] !== trimmed) history.value.push(trimmed);
        if (history.value.length > 50) history.value.shift();
        run(trimmed);
    }

    function run(text: string) {
        const [rawName, ...args] = text.split(/\s+/);
        const name = rawName.toLowerCase();
        switch (name) {
            case "help": return help();
            case "clear": case "cls": lines.value = []; return;
            case "whoami":
                print(user.value);
                print(`${officer.value || "Officer"} · ${station.value}`, "dim");
                return;
            case "date": return void print(formatDate());
            case "pwd": return void print(device.value ? `/home/${user.value}/${device.value.serial}` : `/home/${user.value}`);
            case "uname": return void print(`HYPE OS 4.2.1-forensics ${host.value}-ws01 x86_64`);
            case "echo": return void print(args.join(" "));
            case "history":
                history.value.forEach((h, i) => print(`${String(i + 1).padStart(4)}  ${h}`));
                return;
            case "neofetch": case "about": case "sysinfo": return neofetch();
            case "ls":
                if (device.value) print("DCIM/  Messages/  Contacts/  system/   (encrypted — unlock first)", "dim");
                else print("cases/  evidence/  reports/  tools/", "info");
                return;
            case "cd": return void print("cd: restricted shell — evidence workstation", "warn");
            case "sudo": return void print(`${user.value} is not in the sudoers file. This incident will be reported.`, "err");
            case "devices": case "lsusb": return void devices();
            case "connect": case "attach": return void connect(args[0]);
            case "disconnect": case "detach": return disconnect();
            case "info": return info();
            case "crack": case "bruteforce": case "pincrack": return void crack();
            case "exit": case "logout": case "shutdown": return void logout(name);
            default: print(`command not found: ${rawName}`, "err");
        }
    }

    function help() {
        print("HYPE forensic shell — commands", "head");
        for (const command of COMMANDS) {
            const usage = `${command.name}${command.args ? ` ${command.args}` : ""}`;
            const aliases = command.aliases?.length ? `  (${command.aliases.join(", ")})` : "";
            print(`  ${usage.padEnd(20)}${command.help}${aliases}`);
        }
        print("Keys: Tab completes · ↑/↓ history · Ctrl+C interrupts · Ctrl+L clears · Esc leaves", "dim");
    }

    function neofetch() {
        const art = [
            " _   ___   ______  _____ ",
            "| | | \\ \\ / /  _ \\| ____|",
            "| |_| |\\ V /| |_) |  _|  ",
            "|  _  | | | |  __/| |___ ",
            "|_| |_| |_| |_|   |_____|",
            "                         ",
            "                         ",
        ];
        const title = `${user.value}@${host.value}`;
        const info = [
            title,
            "-".repeat(title.length),
            `OS: ${OS_NAME}`,
            `Host: ${station.value} Workstation`,
            "Kernel: 6.8.12-hype",
            "Shell: hsh 2.1",
            `USB: ${phones.value.length} seized device${phones.value.length === 1 ? "" : "s"}`,
        ];
        art.forEach((row, i) => {
            print(`${row}   ${info[i] ?? ""}`, i < 5 ? "accent" : "out");
        });
    }

    async function devices() {
        const id = ++job;
        busy.value = true;
        print("Scanning USB bus…", "dim");
        const [ok] = await Promise.all([refreshPhones(), sleep(350)]);
        if (!alive(id)) return;
        busy.value = false;
        if (!ok) print("[!] Evidence server unreachable — showing the last scan.", "warn");
        if (!phones.value.length) {
            print("No devices attached. Bring a seized phone in your inventory.", "warn");
            return;
        }
        print(`${"  SLOT".padEnd(8)}${"SERIAL".padEnd(14)}${"MODEL".padEnd(15)}STATUS`, "head");
        for (const phone of phones.value) {
            const left = cooldownLeft(phone);
            const attached = device.value?.serial === phone.serial;
            const status = left > 0 ? `COOLDOWN ${formatLeft(left)}` : "LOCKED";
            const mark = attached ? "* " : "  ";
            print(`${(mark + phone.slot).padEnd(8)}${phone.serial.padEnd(14)}${MODEL.padEnd(15)}${status}${attached ? "  (attached)" : ""}`, left > 0 ? "warn" : "out");
        }
        print("Attach with `connect <serial>` — Tab completes the serial.", "dim");
    }

    function matchSerial(value: string): Phone[] {
        const wanted = value.toUpperCase();
        const exact = phones.value.filter((p) => p.serial.toUpperCase() === wanted);
        return exact.length ? exact : phones.value.filter((p) => p.serial.toUpperCase().startsWith(wanted));
    }

    async function connect(serial?: string) {
        if (!serial) {
            print("usage: connect <serial>", "warn");
            if (phones.value.length) print(`  devices: ${phones.value.map((p) => p.serial).join("  ")}`, "dim");
            return;
        }
        const matches = matchSerial(serial);
        if (!matches.length) return void print(`connect: no such device: ${serial}`, "err");
        if (matches.length > 1) {
            print(`connect: ambiguous serial "${serial}":`, "err");
            print(`  ${matches.map((p) => p.serial).join("  ")}`, "dim");
            return;
        }
        const phone = matches[0];
        if (device.value?.serial === phone.serial) return void print(`connect: already attached to ${phone.serial}`, "warn");

        const id = ++job;
        busy.value = true;
        if (device.value) {
            print(`[*] Detaching ${device.value.serial}`, "dim");
            device.value = null;
        }
        print(`[*] Opening /dev/bus/usb/${phone.serial} …`, "dim");
        await sleep(260);
        if (!alive(id)) return;
        if (!(await progress("[*] Negotiating USB debug bridge", 700, id))) return;
        print("[+] Bridge established (adb 1.0.41, proto 3)", "ok");
        await sleep(220);
        if (!alive(id)) return;
        print("[*] Reading device descriptor…", "dim");
        await sleep(320);
        if (!alive(id)) return;
        print(`    Model ......... ${MODEL}`);
        print(`    Serial ........ ${phone.serial}`);
        print("    Lock screen ... 4-digit PIN");
        print("    Storage ....... encrypted (FBE)");
        device.value = { slot: phone.slot, serial: phone.serial };
        busy.value = false;
        const left = cooldownLeft(phone);
        if (left > 0) print(`[!] Anti-tamper lockout active — retry in ${formatLeft(left)}.`, "warn");
        else print("[+] Attached. Run `crack` to start the PIN bypass, `info` for details.", "ok");
    }

    function disconnect() {
        if (!device.value) return void print("disconnect: no device attached", "warn");
        print(`[*] Detached ${device.value.serial}.`, "dim");
        device.value = null;
    }

    function info() {
        const d = device.value;
        if (!d) return void print("info: no device attached — run `connect <serial>`", "warn");
        const left = cooldownLeft(phoneOf(d.serial));
        const lock = d.pin && !d.pin.includes("_") ? `UNLOCKED — PIN ${d.pin}` : left > 0 ? `LOCKED — anti-tamper cooldown ${formatLeft(left)}` : "LOCKED";
        print(`Device ${d.serial}`, "head");
        print(`  Model ............. ${MODEL}`);
        print(`  Serial ............ ${d.serial}`);
        print(`  Inventory slot .... ${d.slot}`);
        print("  Lock .............. PIN (4 digits)");
        print(`  Status ............ ${lock}`, d.pin ? "ok" : left > 0 ? "warn" : "out");
        print(`  Attempts allowed .. ${d.lives ?? "unknown (run crack)"}`);
    }

    async function logout(name: string) {
        const id = ++job;
        busy.value = true;
        print(name === "shutdown" ? "Broadcast message: the system is going down NOW." : "Logging out…", "dim");
        await sleep(name === "shutdown" ? 700 : 400);
        if (!alive(id)) return;
        exit();
    }

    function preview<T>(mock: T, fail?: string): NuiResponse<T> | null {
        if (isNative) return null;
        return fail ? { success: false, error: fail } : { success: true, data: mock };
    }

    async function crack() {
        const d = device.value;
        if (!d) return void print("crack: no device attached — run `connect <serial>` first", "err");
        if (d.pin && !d.pin.includes("_")) return void print(`crack: ${d.serial} is already unlocked (PIN ${d.pin})`, "warn");

        const id = ++job;
        busy.value = true;
        starting = true;
        try {
            await startCrack(id, d);
        } finally {
            starting = false;
        }
    }

    async function startCrack(id: number, d: NonNullable<typeof device.value>) {
        print("pincrack 2.3 — HYPE forensic suite", "head");
        print("[*] Requesting a bypass session from the evidence server…", "dim");
        const phone = phoneOf(d.serial);
        const left = cooldownLeft(phone);
        const response = preview<StartResult>({ lives: 5, stages: 4, stageSeconds: [9, 8, 7, 6] }, left > 0 ? `device is in anti-tamper lockout, retry in ${formatLeft(left)}` : undefined)
            ?? await fetchNui<StartResult>("hackos:start", { slot: d.slot });
        await sleep(300);
        if (!alive(id)) return;
        if (!response.success || !response.data) {
            busy.value = false;
            return void print(`crack: ${response.error ?? "request denied"}`, "err");
        }

        const lives = Math.max(1, Math.floor(Number(response.data.lives) || 3));
        const stages = Math.max(1, Math.floor(Number(response.data.stages) || 4));
        const seconds = asList<number>(response.data.stageSeconds).map((s) => Number(s) || 8);
        d.lives = lives;

        const intro: [string, Tone?][] = [
            [`[+] Session granted — target ${d.serial} (${MODEL}, 4-digit PIN)`, "ok"],
            [`[*] Anti-tamper wipes the session after ${lives} rejected key${lives === 1 ? "" : "s"}.`, "warn"],
            [`[*] ${stages} stages. Type each bypass key and press Enter — dashes and case don't matter.`],
            ["[*] Ctrl+C aborts (counts as a failed attempt).", "dim"],
        ];
        for (const [text, tone] of intro) {
            print(text, tone);
            await sleep(260);
            if (!alive(id)) return;
        }
        if (!(await progress("[*] Injecting payload", 600, id))) return;

        const launched = await fetchNui("hackos:launched", {}, {});
        if (!alive(id)) return;
        if (!launched.success) {
            busy.value = false;
            return void print(`crack: ${launched.error ?? "session lost"}`, "err");
        }

        print("");
        game.value = { stage: 0, stages, seconds, lives, maxLives: lives, key: "", endsAt: 0, duration: 0, frozenLeft: 0, state: "play", fx: 0 };
        armStage();
    }

    function armStage() {
        const g = game.value;
        if (!g) return;
        const seconds = g.seconds[g.stage] ?? g.seconds[g.seconds.length - 1] ?? 8;
        g.key = makeKey(g.stage);
        g.duration = Math.round(seconds * 1000);
        g.endsAt = Date.now() + g.duration;
        g.frozenLeft = g.duration;
        g.state = "play";
        setInput("");
        if (stageTimer) clearTimeout(stageTimer);
        stageTimer = setTimeout(() => miss(true), g.duration);
    }

    function freeze(g: Game, state: Game["state"]) {
        if (stageTimer) clearTimeout(stageTimer);
        stageTimer = null;
        g.frozenLeft = Math.max(0, g.endsAt - Date.now());
        g.state = state;
    }

    async function submitKey() {
        const g = game.value;
        if (!g || g.state !== "play") return;
        const typed = input.value;
        if (!normalizeKey(typed)) return;
        print(typed, "cmd", "bypass>");
        if (normalizeKey(typed) === normalizeKey(g.key)) return hit(g);
        return miss(false);
    }

    async function hit(g: Game) {
        const id = job;
        freeze(g, "hit");
        g.fx++;
        g.stage++;
        print(`[+] Stage ${g.stage}/${g.stages} cleared — PIN slot ${Math.min(PIN_LENGTH, Math.ceil((g.stage * PIN_LENGTH) / g.stages))} decrypted`, "ok");
        setInput("");
        if (g.stage >= g.stages) return complete(id);
        await sleep(650);
        if (!alive(id) || game.value !== g || g.state !== "hit") return;
        armStage();
    }

    async function miss(timeout: boolean) {
        const g = game.value;
        if (!g || g.state !== "play") return;
        const id = job;
        freeze(g, "miss");
        g.fx++;
        g.lives = Math.max(0, g.lives - 1);
        const left = `${g.lives} attempt${g.lives === 1 ? "" : "s"} left`;
        print(timeout ? `[-] KEY EXPIRED — ACCESS DENIED — ${left}` : `[-] ACCESS DENIED — ${left}`, "err");
        setInput("");
        if (g.lives <= 0) return fail(id, false);
        await sleep(750);
        if (!alive(id) || game.value !== g || (g.state as Game["state"]) !== "miss") return;
        armStage();
    }

    async function complete(id: number) {
        const g = game.value;
        if (!g) return;
        g.state = "decrypt";
        const d = device.value;
        print("[*] Bypass sequence accepted. Decrypting lock screen…", "info");
        const [response, done] = await Promise.all([
            fetchNui<FinishResult>("hackos:finish", { cracked: true }, { cracked: true, pin: "4821" }),
            progress("    decrypt", 1300, id, "accent"),
        ]);
        if (!done || !alive(id)) return;
        game.value = null;

        if (!response.success) {
            busy.value = false;
            return void print(`[!] ${response.error ?? "The evidence server rejected the result."}`, "err");
        }
        const pin = response.data?.cracked && typeof response.data.pin === "string" ? response.data.pin : "";
        if (!pin) {
            busy.value = false;
            return void print("[!] Decryption failed — the device rejected the bypass.", "err");
        }

        print("[+] Lock screen decrypted. Recovered PIN:", "ok");
        const box = print("_".repeat(pin.length), "pin");
        if (d) d.pin = box.t;
        for (let i = 1; i <= pin.length; i++) {
            await sleep(320);
            if (!alive(id)) return;
            box.t = pin.slice(0, i) + "_".repeat(pin.length - i);
            if (d) d.pin = box.t;
        }
        print("    Enter this PIN on the seized phone to unlock it.", "dim");
        busy.value = false;
    }

    async function fail(id: number, aborted: boolean) {
        const g = game.value;
        if (!g) return;
        freeze(g, "fail");
        const d = device.value;
        if (aborted) print("[!] Aborted by operator — counted as a failed attempt.", "warn");
        const response = await fetchNui<FinishResult>("hackos:finish", { cracked: false }, { cracked: false, cooldown: 300 });
        await sleep(450);
        if (!alive(id)) return;
        game.value = null;
        if (!response.success && response.error) print(`[!] ${response.error}`, "err");

        const cooldown = Number(response.data?.cooldown) || 0;
        const minutes = Math.max(1, Math.ceil(cooldown / 60));
        print(cooldown > 0
            ? `DEVICE LOCKED — anti-tamper triggered. Retry in ${minutes} min.`
            : "DEVICE LOCKED — anti-tamper triggered. Retry later.", "err");
        if (d) {
            const phone = phoneOf(d.serial);
            if (phone && cooldown > 0) phone.until = Date.now() + cooldown * 1000;
            if (!isNative && cooldown > 0) {
                const mock = mockPhones.find((p) => p.serial === d.serial);
                if (mock) mock.until = Date.now() + cooldown * 1000;
            }
            print(`[*] ${d.serial} detached.`, "dim");
        }
        device.value = null;
        busy.value = false;
    }

    function interrupt() {
        const g = game.value;
        if (g) {
            if (g.state !== "play" && g.state !== "hit" && g.state !== "miss") return;
            print(`${input.value}^C`, "cmd", "bypass>");
            setInput("");
            return void fail(job, true);
        }
        if (busy.value) {
            if (starting) return;
            job++;
            busy.value = false;
            print("^C", "dim");
            return;
        }
        print(`${input.value}^C`, "cmd", promptText.value);
        setInput("");
        historyIndex = -1;
    }

    function completeInput() {
        const value = input.value;
        const parts = value.split(/\s+/);
        if (parts.length === 1) {
            const word = parts[0].toLowerCase();
            const options = ALL_NAMES.filter((n) => n.startsWith(word));
            if (options.length === 1) return setInput(`${options[0]} `);
            if (options.length > 1) {
                const prefix = commonPrefix(options);
                if (prefix.length > word.length) return setInput(prefix);
                print(value, "cmd", promptText.value);
                print(options.join("  "), "dim");
            }
            return;
        }
        const name = parts[0].toLowerCase();
        if ((name === "connect" || name === "attach") && parts.length === 2) {
            const word = parts[1].toUpperCase();
            const options = phones.value.map((p) => p.serial).filter((s) => s.toUpperCase().startsWith(word));
            if (options.length === 1) return setInput(`${parts[0]} ${options[0]}`);
            if (options.length > 1) {
                const prefix = commonPrefix(options);
                if (prefix.length > word.length) return setInput(`${parts[0]} ${prefix}`);
                print(value, "cmd", promptText.value);
                print(options.join("  "), "dim");
            }
        }
    }

    function historyMove(step: number) {
        if (!history.value.length) return;
        if (historyIndex === -1) {
            if (step > 0) return;
            draft = input.value;
            historyIndex = history.value.length;
        }
        historyIndex += step;
        if (historyIndex < 0) historyIndex = 0;
        if (historyIndex >= history.value.length) {
            historyIndex = -1;
            return setInput(draft);
        }
        setInput(history.value[historyIndex]);
    }

    function key(event: KeyboardEvent) {
        if (!active.value) return;
        const k = event.key;
        event.preventDefault();

        if (k === "Escape") return exit();
        if (phase.value !== "desktop") return;

        if (event.ctrlKey || event.metaKey) {
            const lower = k.toLowerCase();
            if (lower === "c") return interrupt();
            if (lower === "l" && !busy.value) return void (lines.value = []);
            if (lower === "u") return setInput(input.value.slice(cursor.value), 0);
            return;
        }

        const inGame = !!game.value;
        if (inGame ? game.value?.state !== "play" : busy.value) return;

        const maxLength = inGame ? 24 : 120;
        const value = input.value;
        const at = cursor.value;

        switch (k) {
            case "Enter": return void (inGame ? submitKey() : submit());
            case "Backspace":
                if (at > 0) setInput(value.slice(0, at - 1) + value.slice(at), at - 1);
                return;
            case "Delete":
                if (at < value.length) setInput(value.slice(0, at) + value.slice(at + 1), at);
                return;
            case "ArrowLeft": cursor.value = Math.max(0, at - 1); return;
            case "ArrowRight": cursor.value = Math.min(value.length, at + 1); return;
            case "Home": cursor.value = 0; return;
            case "End": cursor.value = value.length; return;
            case "ArrowUp": if (!inGame) historyMove(-1); return;
            case "ArrowDown": if (!inGame) historyMove(1); return;
            case "Tab": if (!inGame) completeInput(); return;
        }

        if (k.length === 1 && value.length < maxLength) {
            setInput(value.slice(0, at) + k + value.slice(at), at + 1);
        }
    }

    onNuiMessage("hackos:open", open);
    onNuiMessage("hackos:close", close);

    if (!isNative && new URLSearchParams(window.location.search).get("view") === "hackos") {
        setTimeout(() => open({ officer: "John Smith", station: "MRPD Forensics", phones: toWire(mockPhones) }), 300);
    }

    return { active, labels, sent, frame, key, open, close, exit };
});
