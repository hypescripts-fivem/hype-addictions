<template>
    <div class="device" :class="{ interactive }">
        <img :src="image" alt="" class="body" draggable="false" />

        <div class="lcd" :class="{ on: power }">
            <template v-if="power">
                <span class="battery"><span /></span>

                <template v-if="phase === 'warm'">
                    <span class="value">{{ countdown }}</span>
                    <span class="unit">WARM UP</span>
                </template>
                <template v-else-if="phase === 'armed'">
                    <span class="value" :class="{ blink: !holding }">BLOW</span>
                    <span class="meter"><span :style="{ width: `${progress * 100}%` }" /></span>
                </template>
                <template v-else-if="phase === 'error'">
                    <span class="value">Err</span>
                    <span class="unit">BLOW AGAIN</span>
                </template>
                <template v-else-if="phase === 'analyzing'">
                    <span class="value">{{ dots }}</span>
                    <span class="unit">WAIT</span>
                </template>
                <template v-else-if="phase === 'result'">
                    <span class="value">{{ reading }}</span>
                    <span class="unit">{{ unitLabel }}</span>
                    <span class="verdict" :class="{ over }">{{ over ? "HIGH" : "LOW" }}</span>
                </template>
            </template>
        </div>

        <button
            type="button"
            class="hot mouthpiece"
            :class="{ blowing: holding }"
            aria-label="Blow"
            @pointerdown.prevent="startBlow"
            @pointerup="stopBlow"
            @pointerleave="stopBlow"
        >
            <span v-for="n in 5" :key="n" class="puff" :style="{ animationDelay: `${n * 0.12}s` }" />
        </button>

        <button type="button" class="hot power locked" aria-label="Power" tabindex="-1" @click="pressPower" />
        <button type="button" class="hot side" aria-label="Unit" @click="unit = (unit + 1) % UNITS.length" />
    </div>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, ref, watch } from "vue";
import image from "@/assets/breathalyzer.png";

const props = withDefaults(defineProps<{
    interactive?: boolean;
    holdSeconds?: number;
    promille?: number | null;
}>(), { interactive: false, holdSeconds: 4, promille: null });

const emit = defineEmits<{ done: [] }>();

type Phase = "warm" | "armed" | "error" | "analyzing" | "result";

const UNITS = [
    { label: "‰ BAC", convert: (p: number) => p.toFixed(3) },
    { label: "mg/L BrAC", convert: (p: number) => (p / 2.1).toFixed(3) },
    { label: "% BAC", convert: (p: number) => (p / 10).toFixed(3) },
];

const WARM_SECONDS = 3;

const power = ref(true);
const phase = ref<Phase>("analyzing");
const countdown = ref(WARM_SECONDS);
const progress = ref(0);
const holding = ref(false);
const unit = ref(0);
const dots = ref("-");
const finished = ref(false);

const unitLabel = computed(() => UNITS[unit.value].label);
const reading = computed(() => UNITS[unit.value].convert(props.promille ?? 0));
const over = computed(() => (props.promille ?? 0) >= 0.5);

let timers: ReturnType<typeof setTimeout>[] = [];
let frame = 0;
let started = 0;

const dotTimer = setInterval(() => { dots.value = dots.value.length >= 4 ? "-" : `${dots.value}-`; }, 250);

function later(fn: () => void, ms: number) {
    timers.push(setTimeout(fn, ms));
}

function clearTimers() {
    timers.forEach(clearTimeout);
    timers = [];
}

function warmUp() {
    phase.value = "warm";
    countdown.value = WARM_SECONDS;
    for (let step = 1; step <= WARM_SECONDS; step++) {
        later(() => {
            if (!power.value) return;
            countdown.value = WARM_SECONDS - step;
            if (step === WARM_SECONDS) {
                phase.value = "armed";
                progress.value = 0;
            }
        }, step * 1000);
    }
}

function pressPower() {
}

function tick() {
    if (!holding.value) return;
    progress.value = Math.min(1, (performance.now() - started) / (props.holdSeconds * 1000));

    if (progress.value >= 1) {
        holding.value = false;
        finished.value = true;
        phase.value = "analyzing";
        emit("done");
        return;
    }
    frame = requestAnimationFrame(tick);
}

function startBlow() {
    if (!props.interactive || !power.value || phase.value !== "armed") return;
    holding.value = true;
    started = performance.now();
    frame = requestAnimationFrame(tick);
}

function stopBlow() {
    if (!holding.value) return;
    holding.value = false;
    cancelAnimationFrame(frame);

    if (progress.value < 1) {
        phase.value = "error";
        progress.value = 0;
        later(() => { if (power.value && phase.value === "error") phase.value = "armed"; }, 1500);
    }
}

watch(() => props.promille, (value) => {
    if (value === null || value === undefined) return;
    finished.value = true;
    later(() => { if (power.value) phase.value = "result"; }, props.interactive ? 1600 : 1200);
}, { immediate: true });

if (props.interactive) warmUp();

onBeforeUnmount(() => {
    clearTimers();
    clearInterval(dotTimer);
    cancelAnimationFrame(frame);
});
</script>

<style scoped>
.device {
    position: relative;
    width: 300px;
    user-select: none;
}

.body {
    display: block;
    width: 100%;
    pointer-events: none;
}

.lcd {
    position: absolute;
    left: 53.95%;
    top: 27.56%;
    width: 31.05%;
    height: 25.28%;
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 3px;
    color: #f4f7ff;
    font-family: "Courier New", monospace;
    font-weight: 700;
    line-height: 1;
    pointer-events: none;
}

.lcd.on {
    background: radial-gradient(ellipse at 50% 40%, rgba(120, 150, 255, 0.08), transparent 70%);
}

.battery {
    position: absolute;
    top: 8%;
    right: 8%;
    width: 15px;
    height: 7px;
    border: 1px solid currentColor;
    border-radius: 1px;
    padding: 1px;
}

.battery span {
    display: block;
    width: 80%;
    height: 100%;
    background: currentColor;
}

.value {
    font-size: 22px;
    letter-spacing: 1px;
    text-shadow: 0 0 4px rgba(200, 220, 255, 0.5);
}

.unit {
    font-size: 8px;
    letter-spacing: 1px;
    opacity: 0.9;
}

.verdict {
    margin-top: 2px;
    padding: 1px 5px;
    border: 1px solid currentColor;
    font-size: 8px;
    letter-spacing: 1px;
}

.verdict.over {
    color: #ff8a80;
}

.blink {
    animation: blink 0.8s steps(1) infinite;
}

@keyframes blink {
    50% {
        opacity: 0;
    }
}

.meter {
    width: 78%;
    height: 6px;
    border: 1px solid currentColor;
}

.meter span {
    display: block;
    height: 100%;
    background: currentColor;
}

.hot {
    position: absolute;
    background: transparent;
    border-radius: 999px;
    transition: background 0.15s, box-shadow 0.15s;
}

.interactive .hot {
    cursor: pointer;
}

.interactive .hot:hover {
    box-shadow: 0 0 0 2px rgba(138, 180, 248, 0.7);
}

.hot:active {
    background: rgba(255, 255, 255, 0.15);
}

.mouthpiece {
    left: 0.26%;
    top: 1.59%;
    width: 34.47%;
    height: 19.82%;
    border-radius: 10px;
}

.power {
    left: 64.17%;
    top: 60.58%;
    width: 10.28%;
    height: 8.89%;
}



.power.locked {
    cursor: default;
    box-shadow: none !important;
    background: transparent !important;
}

.side {
    left: 37.4%;
    top: 41.23%;
    width: 4.5%;
    height: 15.49%;
    border-radius: 4px;
}

.puff {
    position: absolute;
    left: 2px;
    top: 50%;
    width: 12px;
    height: 12px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.6);
    opacity: 0;
    transform: translate(0, -50%);
}

.mouthpiece.blowing .puff {
    animation: puff 0.6s ease-out infinite;
}

@keyframes puff {
    0% {
        opacity: 0.75;
        transform: translate(0, -50%) scale(0.6);
    }
    100% {
        opacity: 0;
        transform: translate(-30px, -50%) scale(1.7);
    }
}
</style>
