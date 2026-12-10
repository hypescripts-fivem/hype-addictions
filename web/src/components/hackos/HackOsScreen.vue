<template>
    <div class="hos">
        <div v-if="!frame" class="tty idle">
            <pre class="banner">{{ BANNER }}</pre>
            <div class="ln">&nbsp;</div>
            <div class="ln">{{ OS_NAME }} {{ hostname }} tty1</div>
            <div class="ln">&nbsp;</div>
            <div class="ln">{{ stationName }} evidence workstation</div>
            <div class="ln">Authorized personnel only. All activity is logged.</div>
            <div class="ln">&nbsp;</div>
            <div class="ln t-dim">{{ longDate }}</div>
            <div class="ln">&nbsp;</div>
            <div class="ln">{{ hostname }} login: <span class="cursor">&nbsp;</span></div>
        </div>

        <div v-else-if="frame.phase === 'boot'" class="tty">
            <div v-for="(line, i) in frame.boot" :key="i" class="ln" :class="`t-${line.c ?? 'out'}`">
                <template v-if="bootStatus(line.t)">[<span :class="bootStatus(line.t)!.c">{{ bootStatus(line.t)!.tag }}</span>]{{ bootStatus(line.t)!.rest }}</template>
                <template v-else>{{ line.t || " " }}</template>
            </div>
            <template v-if="frame.bootProgress >= 1">
                <div class="ln">&nbsp;</div>
                <div class="ln">{{ OS_NAME }} {{ hostname }} tty1</div>
                <div class="ln">&nbsp;</div>
                <div class="ln">{{ hostname }} login: {{ frame.user }}</div>
                <div class="ln">Password:</div>
                <div class="ln">&nbsp;</div>
                <div class="ln">Welcome to {{ OS_NAME }} ({{ stationName }})</div>
                <div class="ln">&nbsp;</div>
                <div class="ln">&nbsp;* Officer:  {{ frame.officer || frame.user }}</div>
                <div class="ln">&nbsp;* Evidence: /evidence (encrypted, read-only)</div>
                <div class="ln">&nbsp;* USB bus:  {{ frame.devices }} seized device{{ frame.devices === 1 ? "" : "s" }}</div>
                <div class="ln">&nbsp;</div>
                <div class="ln t-dim">[starting tmux]</div>
            </template>
            <div class="ln"><span class="cursor">&nbsp;</span></div>
        </div>

        <div v-else class="tmux">
            <div class="panes">
                <section class="pane main">
                    <div class="ptitle active"><span>0:{{ windowName }}</span></div>
                    <div ref="body" class="pbody">
                        <template v-for="(line, i) in frame.lines" :key="i">
                            <div v-if="line.c === 'pin'" class="box pinbox">
                                <div class="legend"><span class="t-ok">recovered pin: {{ line.t.replace(/_/g, "*") }}</span></div>
                                <div class="big">
                                    <pre v-for="(char, n) in line.t.split('')" :key="`${n}${char}`" class="glyph" :class="char === '_' ? 'pending' : 'shown'">{{ bigGlyph(char) }}</pre>
                                </div>
                            </div>
                            <div v-else class="ln" :class="`t-${line.c ?? 'out'}`">
                                <template v-if="line.c === 'cmd'"><span v-for="(part, n) in promptParts(line.p ?? '')" :key="n" :class="part.c">{{ part.t }}</span>{{ line.t }}</template>
                                <template v-else>{{ line.t || " " }}</template>
                            </div>
                        </template>

                        <div v-if="game" :key="`game-${game.fx}`" class="box game hud" :class="`s-${game.state}`">
                            <div class="legend">
                                <span>pincrack 2.3 ── stage {{ Math.min(game.stage + 1, game.stages) }}/{{ game.stages }}</span>
                                <span>tries <span class="t-ok sq">{{ "■".repeat(game.lives) }}</span><span class="t-err sq">{{ "□".repeat(Math.max(0, game.maxLives - game.lives)) }}</span></span>
                            </div>
                            <div class="ln t-dim">{{ game.state === "decrypt" ? "status" : game.state === "fail" ? "status" : "bypass key" }}</div>
                            <div v-if="game.state === 'decrypt'" class="hud-key t-info">DECRYPTING LOCK SCREEN...</div>
                            <div v-else-if="game.state === 'fail'" class="hud-key t-err">LOCKED OUT</div>
                            <div v-else class="hud-key"><span v-for="(k, n) in keyChars" :key="n" :class="k.c">{{ k.t }}</span></div>
                            <div class="ln">&nbsp;</div>
                            <div class="ln">
                                <span class="t-dim">time  </span>[<span :class="timerTone">{{ timeBar.on }}</span><span class="t-dim">{{ timeBar.off }}</span>] <span :class="timerTone">{{ timerText }}</span>
                            </div>
                            <div class="ln">
                                <span class="t-dim">pin   </span><template v-for="n in 4" :key="n">[<span :class="n <= slotsOpen ? 't-ok' : 't-dim'">{{ n <= slotsOpen ? "*" : "_" }}</span>]{{ n < 4 ? " " : "" }}</template>
                            </div>
                        </div>

                        <div v-if="frame.prompt" class="ln">
                            <span v-for="(part, n) in promptParts(frame.prompt)" :key="n" :class="part.c">{{ part.t }}</span>{{ frame.input.slice(0, frame.cursor) }}<span class="cursor">{{ frame.input[frame.cursor] ?? " " }}</span>{{ frame.input.slice(frame.cursor + 1) }}
                        </div>
                        <div v-else class="ln"><span class="cursor steady">&nbsp;</span></div>
                    </div>
                </section>

                <div class="vsep" />

                <div class="side">
                    <section class="pane device">
                        <div class="ptitle"><span>1:device</span></div>
                        <div class="pbody">
                            <div class="ln flex justify-between t-dim"><span>Every 1.0s: devinfo</span><span>{{ clockLong }}</span></div>
                            <div class="ln">&nbsp;</div>
                            <template v-if="frame.device">
                                <div class="ln"><span class="k">serial</span><span class="t-head">{{ frame.device.serial }}</span></div>
                                <div class="ln"><span class="k">model</span>HYPE Burner</div>
                                <div class="ln"><span class="k">slot</span>{{ frame.device.slot }}</div>
                                <div class="ln"><span class="k">lock</span>PIN (4)</div>
                                <div class="ln">
                                    <span class="k">tries</span>
                                    <template v-if="tries"><span class="t-ok sq">{{ tries.on }}</span><span class="t-err sq">{{ tries.off }}</span></template>
                                    <span v-else class="t-dim">? (run crack)</span>
                                </div>
                                <div class="ln"><span class="k">pin</span><span v-for="(p, n) in pinChars" :key="`${n}${p.t}`" :class="p.c">{{ p.t }}{{ n < 3 ? " " : "" }}</span></div>
                                <div v-if="game" class="ln"><span class="k">stage</span>{{ Math.min(game.stage + 1, game.stages) }}/{{ game.stages }}</div>
                                <div class="ln">&nbsp;</div>
                                <div class="ln"><span class="k">status</span><span :class="deviceState.c">{{ deviceState.t }}</span></div>
                            </template>
                            <template v-else>
                                <div class="ln t-dim">no device attached</div>
                                <div class="ln">&nbsp;</div>
                                <div class="ln"><span class="k">usb</span>{{ frame.devices }} seized device{{ frame.devices === 1 ? "" : "s" }}</div>
                                <div class="ln"><span class="k">next</span><span class="t-dim">devices, connect &lt;serial&gt;</span></div>
                            </template>
                        </div>
                    </section>

                    <section class="pane notes">
                        <div class="ptitle"><span>2:notes</span></div>
                        <div class="pbody">
                            <div class="ln t-dim"># ~/NOTES</div>
                            <div v-for="row in reference" :key="row[0]" class="ln"><span class="cmdref">{{ row[0] }}</span><span class="t-dim">{{ row[1] }}</span></div>
                            <div class="ln">&nbsp;</div>
                            <div class="ln t-dim">^C abort  ^L clear  Esc leave</div>
                        </div>
                    </section>
                </div>
            </div>

            <div class="status">
                <span>[{{ hostname }}] 0:{{ windowName }}*</span>
                <span>"{{ frame.user }}@{{ frame.host }}" {{ clockShort }} {{ dateShort }}</span>
            </div>
        </div>
    </div>
</template>

<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from "vue";
import type { HackOsFrame } from "./frame";

const props = defineProps<{
    frame: HackOsFrame | null;
    station?: string;
}>();

const OS_NAME = "HYPE OS 4.2.1 LTS";

const BANNER = [
    "██╗  ██╗██╗   ██╗██████╗ ███████╗     ██████╗ ███████╗",
    "██║  ██║╚██╗ ██╔╝██╔══██╗██╔════╝    ██╔═══██╗██╔════╝",
    "███████║ ╚████╔╝ ██████╔╝█████╗      ██║   ██║███████╗",
    "██╔══██║  ╚██╔╝  ██╔═══╝ ██╔══╝      ██║   ██║╚════██║",
    "██║  ██║   ██║   ██║     ███████╗    ╚██████╔╝███████║",
    "╚═╝  ╚═╝   ╚═╝   ╚═╝     ╚══════╝     ╚═════╝ ╚══════╝",
].join("\n");

const DIGITS: Record<string, string[]> = {
    "0": [" ██████╗ ", "██╔═████╗", "██║██╔██║", "████╔╝██║", "╚██████╔╝", " ╚═════╝ "],
    "1": [" ██╗", "███║", "╚██║", " ██║", " ██║", " ╚═╝"],
    "2": ["██████╗ ", "╚════██╗", " █████╔╝", "██╔═══╝ ", "███████╗", "╚══════╝"],
    "3": ["██████╗ ", "╚════██╗", " █████╔╝", " ╚═══██╗", "██████╔╝", "╚═════╝ "],
    "4": ["██╗  ██╗", "██║  ██║", "███████║", "╚════██║", "     ██║", "     ╚═╝"],
    "5": ["███████╗", "██╔════╝", "███████╗", "╚════██║", "███████║", "╚══════╝"],
    "6": [" ██████╗ ", "██╔════╝ ", "███████╗ ", "██╔═══██╗", "╚██████╔╝", " ╚═════╝ "],
    "7": ["███████╗", "╚════██║", "    ██╔╝", "   ██╔╝ ", "   ██║  ", "   ╚═╝  "],
    "8": [" █████╗ ", "██╔══██╗", "╚█████╔╝", "██╔══██╗", "╚█████╔╝", " ╚════╝ "],
    "9": [" █████╗ ", "██╔══██╗", "╚██████║", " ╚═══██║", " █████╔╝", " ╚════╝ "],
    _: ["░░░░░░░░", "░░░░░░░░", "░░░░░░░░", "░░░░░░░░", "░░░░░░░░", "        "],
};

function bigGlyph(char: string): string {
    const rows = DIGITS[char] ?? DIGITS._;
    const width = Math.max(...rows.map((r) => r.length));
    return rows.map((r) => r.padEnd(width)).join("\n");
}

const reference: [string, string][] = [
    ["devices", "list seized phones"],
    ["connect <serial>", "attach (Tab)"],
    ["crack", "bypass the PIN"],
    ["info", "phone details"],
    ["help", "all commands"],
];

const stationName = computed(() => props.frame?.station || props.station || "Police Forensics");
const hostname = computed(() => stationName.value.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 24) || "forensics");

const now = ref(new Date());
let clockTimer: ReturnType<typeof setInterval> | null = null;
const pad = (n: number) => String(n).padStart(2, "0");
const clockShort = computed(() => `${pad(now.value.getHours())}:${pad(now.value.getMinutes())}`);
const clockLong = computed(() => `${clockShort.value}:${pad(now.value.getSeconds())}`);
const dateShort = computed(() => `${pad(now.value.getDate())}-${now.value.toLocaleDateString("en-US", { month: "short" })}-${String(now.value.getFullYear()).slice(-2)}`);
const longDate = computed(() => {
    const d = now.value;
    const day = d.toLocaleDateString("en-US", { weekday: "short" });
    const month = d.toLocaleDateString("en-US", { month: "short" });
    return `${day} ${month} ${String(d.getDate()).padStart(2)} ${clockLong.value} ${d.getFullYear()}`;
});

function promptParts(prompt: string): { t: string; c?: string }[] {
    const match = /^([^:\s]+):(.*)\$$/.exec(prompt);
    if (match) return [{ t: match[1], c: "p-user" }, { t: ":" }, { t: match[2], c: "p-path" }, { t: "$ " }];
    return prompt ? [{ t: `${prompt} `, c: "p-key" }] : [];
}

function bootStatus(text: string): { tag: string; rest: string; c: string } | null {
    const match = /^\[( {2}OK {2}|FAILED|DEPEND| WARN )\](.*)$/.exec(text);
    if (!match) return null;
    return { tag: match[1], rest: match[2], c: match[1].includes("OK") ? "t-ok" : match[1].includes("WARN") ? "t-warn" : "t-err" };
}

const game = computed(() => props.frame?.game);
const windowName = computed(() => (game.value ? "pincrack" : "bash"));

const keyChars = computed(() => {
    const g = game.value;
    if (!g) return [];
    if (g.state === "hit") return g.key.split("").map((char) => ({ t: char, c: char === "-" ? "t-dim" : "t-ok" }));
    if (g.state === "miss") return g.key.split("").map((char) => ({ t: char, c: char === "-" ? "t-dim" : "t-err" }));
    const typed = (props.frame?.input ?? "").replace(/[\s-]/g, "").toUpperCase();
    let index = 0;
    return g.key.split("").map((char) => {
        if (char === "-") return { t: char, c: "t-dim" };
        const typedChar = typed[index++];
        if (typedChar === undefined) return { t: char, c: "" };
        return { t: char, c: typedChar === char.toUpperCase() ? "t-ok" : "t-err" };
    });
});

const slotsOpen = computed(() => {
    const g = game.value;
    if (!g) return 0;
    if (g.state === "decrypt") return 4;
    return Math.min(4, Math.floor((g.stage * 4) / g.stages));
});

let receivedAt = performance.now();
const clockNow = ref(performance.now());
let ticker: ReturnType<typeof setInterval> | null = null;

function syncTicker() {
    const running = game.value?.state === "play";
    if (running && !ticker) ticker = setInterval(() => (clockNow.value = performance.now()), 50);
    if (!running && ticker) {
        clearInterval(ticker);
        ticker = null;
    }
}

const timeLeft = computed(() => {
    const g = game.value;
    if (!g) return 0;
    if (g.state !== "play") return g.left;
    return Math.max(0, g.left - (clockNow.value - receivedAt));
});

const BAR_WIDTH = 40;
const timerFraction = computed(() => {
    if (game.value?.state === "decrypt") return 1;
    return game.value ? Math.max(0, Math.min(1, timeLeft.value / game.value.duration)) : 0;
});
const timeBar = computed(() => {
    const on = Math.round(timerFraction.value * BAR_WIDTH);
    return { on: "#".repeat(on), off: "-".repeat(BAR_WIDTH - on) };
});
const timerText = computed(() => (game.value?.state === "decrypt" ? "done" : `${(timeLeft.value / 1000).toFixed(1)}s`));
const timerTone = computed(() => (game.value?.state === "decrypt" ? "t-info" : game.value?.state === "fail" ? "t-err" : timerFraction.value > 0.5 ? "t-ok" : timerFraction.value > 0.25 ? "t-warn" : "t-err"));

const tries = computed(() => {
    const g = game.value;
    const total = g?.maxLives ?? props.frame?.device?.lives;
    if (!total) return null;
    const left = Math.max(0, Math.min(total, g ? g.lives : total));
    return { on: "■".repeat(left), off: "□".repeat(total - left) };
});

const pinChars = computed(() => {
    const pin = props.frame?.device?.pin;
    if (pin) return pin.padEnd(4, "_").slice(0, 4).split("").map((char) => (char === "_" ? { t: "_", c: "t-dim" } : { t: char, c: "t-ok bold" }));
    return Array.from({ length: 4 }, (_, n) => (n < slotsOpen.value ? { t: "*", c: "t-info" } : { t: "_", c: "t-dim" }));
});

const deviceState = computed(() => {
    const d = props.frame?.device;
    const g = game.value;
    if (g?.state === "decrypt") return { t: "DECRYPTING", c: "t-info" };
    if (g?.state === "fail") return { t: "ANTI-TAMPER", c: "t-err" };
    if (g) return { t: "CRACKING", c: "t-warn" };
    if (!d) return { t: "", c: "" };
    if (d.status === "unlocked") return { t: "UNLOCKED", c: "t-ok" };
    if (d.pin) return { t: "DECRYPTING", c: "t-info" };
    if (d.status === "cooldown") return { t: `COOLDOWN ${d.cooldown ?? ""}`.trim(), c: "t-warn" };
    return { t: "LOCKED", c: "t-err" };
});

const body = ref<HTMLElement | null>(null);

watch(() => props.frame, async () => {
    receivedAt = performance.now();
    clockNow.value = receivedAt;
    syncTicker();
    await nextTick();
    if (body.value) body.value.scrollTop = body.value.scrollHeight;
});

onMounted(() => {
    clockTimer = setInterval(() => (now.value = new Date()), 1000);
});

onBeforeUnmount(() => {
    if (clockTimer) clearInterval(clockTimer);
    if (ticker) clearInterval(ticker);
});
</script>

<style scoped>
.hos {
    --bg: #0c0c0c;
    --fg: #d3d7cf;
    --white: #eeeeec;
    --dim: #888a85;
    --line: #4a4a4a;
    --green: #4e9a06;
    --bgreen: #8ae234;
    --red: #ef2929;
    --yellow: #fce94f;
    --cyan: #34c6c8;
    --blue: #729fcf;
    --lh: 22.5px;
    position: relative;
    width: 1280px;
    height: 720px;
    overflow: hidden;
    background: var(--bg);
    color: var(--fg);
    font-family: Consolas, "DejaVu Sans Mono", "Liberation Mono", "JetBrains Mono", "Courier New", monospace;
    font-size: 16px;
    line-height: var(--lh);
    font-variant-ligatures: none;
    user-select: none;
}

pre {
    margin: 0;
    font: inherit;
}

.ln {
    min-height: var(--lh);
    white-space: pre-wrap;
    word-break: break-all;
}

.bold { font-weight: 700; }
.sq { letter-spacing: 0.25em; }
.t-out { color: var(--fg); }
.t-dim { color: var(--dim); }
.t-cmd { color: var(--white); }
.t-ok { color: var(--bgreen); }
.t-err { color: var(--red); }
.t-warn { color: var(--yellow); }
.t-info { color: var(--cyan); }
.t-accent { color: var(--blue); }
.t-head { color: var(--white); font-weight: 700; }

.p-user { color: var(--bgreen); font-weight: 700; }
.p-path { color: var(--blue); font-weight: 700; }
.p-key { color: var(--yellow); font-weight: 700; }

.cursor {
    background: var(--fg);
    color: var(--bg);
    animation: blink 1s step-end infinite;
}

.cursor.steady {
    animation: none;
}

@keyframes blink {
    50% {
        background: transparent;
        color: inherit;
    }
}

.tty {
    position: absolute;
    inset: 0;
    padding: 6px 10px;
    overflow: hidden;
}

.tty.idle {
    padding: 28px 32px;
    font-size: 19px;
    --lh: 26px;
    line-height: var(--lh);
}

.banner {
    line-height: 1;
    color: var(--white);
}

.tmux {
    position: absolute;
    inset: 0;
    display: flex;
    flex-direction: column;
}

.panes {
    flex: 1;
    min-height: 0;
    display: flex;
}

.pane {
    min-height: 0;
    display: flex;
    flex-direction: column;
}

.pane.main {
    flex: 1;
    min-width: 0;
}

.side {
    width: 31%;
    flex-shrink: 0;
    display: flex;
    flex-direction: column;
}

.pane.device {
    height: calc(var(--lh) * 15);
    flex-shrink: 0;
}

.pane.notes {
    flex: 1;
}

.ptitle {
    height: var(--lh);
    flex-shrink: 0;
    display: flex;
    align-items: center;
    color: var(--line);
    white-space: pre;
}

.ptitle::before,
.ptitle::after {
    content: "";
    height: 1px;
    background: currentColor;
}

.ptitle::before {
    width: 1ch;
}

.ptitle::after {
    flex: 1;
}

.ptitle span {
    padding: 0 1ch;
    color: var(--dim);
}

.ptitle.active {
    color: var(--green);
    margin-right: -0.5ch;
}

.ptitle.active span {
    color: var(--bgreen);
}

.side .ptitle {
    margin-left: -0.5ch;
}

.vsep {
    position: relative;
    width: 1ch;
    flex-shrink: 0;
}

.vsep::before {
    content: "";
    position: absolute;
    left: 50%;
    top: calc(var(--lh) / 2);
    bottom: 0;
    border-left: 1px solid var(--line);
}

.pbody {
    flex: 1;
    min-height: 0;
    overflow: hidden;
    padding: 0 1ch;
}

.k {
    display: inline-block;
    width: 8ch;
    color: var(--dim);
}

.cmdref {
    display: inline-block;
    width: 18ch;
    color: var(--fg);
}

.status {
    height: var(--lh);
    flex-shrink: 0;
    display: flex;
    justify-content: space-between;
    padding: 0 1ch;
    background: var(--green);
    color: #000;
    white-space: pre;
}

.box {
    position: relative;
    margin: calc(var(--lh) / 2) 0 calc(var(--lh) / 2);
    padding: calc(var(--lh) / 2) 2ch calc(var(--lh) / 2 - 2px);
    border: 1px solid var(--line);
}

.legend {
    position: absolute;
    top: calc(var(--lh) / -2 - 0.5px);
    left: 1ch;
    right: 1ch;
    height: var(--lh);
    display: flex;
    justify-content: space-between;
    white-space: pre;
}

.legend > span {
    padding: 0 1ch;
    background: var(--bg);
}

.game.s-hit { animation: flash-ok 0.6s step-end; }
.game.s-miss { animation: flash-err 0.6s step-end; }
.game.s-fail { border-color: var(--red); }
.game.s-decrypt { border-color: var(--cyan); }

@keyframes flash-ok {
    0% { border-color: var(--bgreen); }
    100% { border-color: var(--line); }
}

@keyframes flash-err {
    0% { border-color: var(--red); }
    100% { border-color: var(--line); }
}

.hud-key {
    font-size: 34px;
    line-height: calc(var(--lh) * 2);
    letter-spacing: 0.12em;
    color: var(--white);
    white-space: pre;
}

.hud-key.t-err { color: var(--red); }
.hud-key.t-info { color: var(--cyan); }

.pinbox {
    width: fit-content;
    min-width: 34ch;
    border-color: var(--green);
}

.big {
    height: calc(var(--lh) * 5);
    display: flex;
    align-items: center;
    gap: 2ch;
}

.glyph {
    line-height: 1;
    color: var(--bgreen);
}

.glyph.pending {
    color: #3a3a3a;
}

.glyph.shown {
    animation: reveal 0.35s step-end;
}

@keyframes reveal {
    0% {
        background: var(--bgreen);
        color: var(--bg);
    }
    100% {
        background: transparent;
    }
}
</style>
