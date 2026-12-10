<template>
    <div class="kit">
        <div class="cassette">
            <img :src="image" alt="" class="body" draggable="false" />

            <div class="window">
                <span class="flow" :style="{ width: `${flow * 100}%` }" />
                <span v-if="showC" class="line" :style="{ left: `${C_IN_WINDOW}%` }" />
                <span v-if="showT" class="line faint" :style="{ left: `${T_IN_WINDOW}%` }" />
            </div>

            <span class="well" :class="{ wet: phase !== 'swab' }" />
        </div>

        <button
            v-if="interactive && (phase === 'swab' || phase === 'apply')"
            type="button"
            class="swab"
            :class="{ holding, applying: phase === 'apply' }"
            aria-label="Hold the swab"
            @pointerdown.prevent="startHold"
            @pointerup="stopHold"
            @pointerleave="stopHold"
        >
            <span class="stick" />
            <span class="sponge">
                <span class="soak" :style="{ height: `${soak * 100}%` }" />
            </span>
        </button>

        <div class="status">
            <template v-if="phase === 'swab'">
                <p class="title">{{ holding ? "Collecting saliva…" : "Hold the swab in your mouth" }}</p>
                <span class="bar"><span :style="{ width: `${soak * 100}%` }" /></span>
            </template>
            <p v-else-if="phase === 'apply'" class="title">Applying the sample…</p>
            <template v-else-if="phase === 'develop'">
                <p class="title">Developing</p>
                <span class="bar"><span :style="{ width: `${flow * 100}%` }" /></span>
            </template>
            <p v-else-if="phase === 'result'" class="title" :class="positive ? 'bad' : 'good'">
                {{ positive ? "Drugs detected" : "No drugs detected" }}
            </p>
            <p class="hint">C = control line · T = test line (no T line means positive)</p>
        </div>
    </div>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, ref, watch } from "vue";
import image from "@/assets/drug-test.png";

const props = withDefaults(defineProps<{
    interactive?: boolean;
    holdSeconds?: number;
    positive?: boolean | null;
}>(), { interactive: false, holdSeconds: 3, positive: null });

const emit = defineEmits<{ done: [] }>();

const C_IN_WINDOW = ((36.456 - 28.668) / 23.251) * 100;
const T_IN_WINDOW = ((45.598 - 28.668) / 23.251) * 100;
const DEVELOP_MS = 4500;

type Phase = "swab" | "apply" | "develop" | "result";

const phase = ref<Phase>(props.interactive ? "swab" : "develop");
const soak = ref(0);
const holding = ref(false);
const flow = ref(0);
const positive = computed(() => props.positive === true);

const showT = computed(() => props.positive === false && 1 - flow.value <= T_IN_WINDOW / 100);
const showC = computed(() => props.positive !== null && 1 - flow.value <= C_IN_WINDOW / 100);

let frame = 0;
let last = 0;
let timers: ReturnType<typeof setTimeout>[] = [];

function soakTick(now: number) {
    if (!holding.value) return;
    soak.value = Math.min(1, soak.value + (now - last) / (props.holdSeconds * 1000));
    last = now;

    if (soak.value >= 1) {
        holding.value = false;
        phase.value = "apply";
        timers.push(setTimeout(() => {
            phase.value = "develop";
            emit("done");
            develop();
        }, 900));
        return;
    }
    frame = requestAnimationFrame(soakTick);
}

function startHold() {
    if (phase.value !== "swab") return;
    holding.value = true;
    last = performance.now();
    frame = requestAnimationFrame(soakTick);
}

function stopHold() {
    holding.value = false;
    cancelAnimationFrame(frame);
}

function develop() {
    const start = performance.now();
    const step = (now: number) => {
        flow.value = Math.min(1, (now - start) / DEVELOP_MS);
        if (flow.value < 1) frame = requestAnimationFrame(step);
        else if (props.positive !== null) phase.value = "result";
    };
    frame = requestAnimationFrame(step);
}

watch(() => props.positive, (value) => {
    if (value !== null && flow.value >= 1) phase.value = "result";
});

if (!props.interactive) develop();

onBeforeUnmount(() => {
    cancelAnimationFrame(frame);
    timers.forEach(clearTimeout);
});
</script>

<style scoped>
.kit {
    position: relative;
    width: 440px;
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 12px;
    user-select: none;
}

.cassette {
    position: relative;
    width: 100%;
}

.body {
    display: block;
    width: 100%;
    pointer-events: none;
}

.window {
    position: absolute;
    left: 29.4%;
    top: 41.4%;
    width: 22%;
    height: 10.9%;
    overflow: hidden;
    border-radius: 2px;
}

.flow {
    position: absolute;
    right: 0;
    top: 0;
    bottom: 0;
    background: linear-gradient(90deg, rgba(220, 120, 160, 0.1), rgba(214, 120, 150, 0.32) 40%, rgba(214, 120, 150, 0.22));
    transition: width 0.1s linear;
}

.line {
    position: absolute;
    top: 6%;
    bottom: 6%;
    width: 5px;
    transform: translateX(-50%);
    border-radius: 1px;
    background: #b4123a;
    animation: appear 0.8s ease-out;
}

.line.faint {
    background: rgba(180, 18, 58, 0.6);
}

@keyframes appear {
    from {
        opacity: 0;
    }
    to {
        opacity: 1;
    }
}

.well {
    position: absolute;
    left: 76.9%;
    top: 30.5%;
    width: 12%;
    aspect-ratio: 1;
    border-radius: 999px;
    transform: translate(-50%, -50%);
    transition: background 0.8s;
}

.well.wet {
    background: radial-gradient(circle, rgba(214, 120, 150, 0.35), rgba(214, 120, 150, 0) 70%);
}

.swab {
    position: absolute;
    right: -18px;
    top: -86px;
    width: 34px;
    height: 120px;
    display: flex;
    flex-direction: column;
    align-items: center;
    cursor: pointer;
    transition: transform 0.9s ease-in-out;
}

.swab.applying {
    transform: translate(-112px, 120px) rotate(90deg);
}

.sponge {
    position: relative;
    order: -1;
    width: 30px;
    height: 46px;
    border-radius: 10px;
    overflow: hidden;
    background: #f2f4f7;
    box-shadow: inset 0 0 0 2px rgba(0, 0, 0, 0.08), 0 3px 8px rgba(0, 0, 0, 0.35);
}

.swab:hover .sponge {
    box-shadow: inset 0 0 0 2px rgba(0, 0, 0, 0.08), 0 0 0 3px rgba(138, 180, 248, 0.7);
}

.soak {
    position: absolute;
    left: 0;
    right: 0;
    bottom: 0;
    background: linear-gradient(0deg, #6aa7e8, #9cc6f2);
}

.swab.holding .sponge {
    transform: scale(0.95);
}

.stick {
    width: 8px;
    flex: 1;
    border-radius: 4px;
    background: linear-gradient(90deg, #d7dbe2, #ffffff, #c9ced6);
}

.status {
    min-width: 280px;
    padding: 8px 14px;
    border-radius: 12px;
    background: rgba(10, 10, 10, 0.78);
    color: #fff;
    text-align: center;
}

.title {
    font-size: 13px;
    font-weight: 600;
}

.title.bad {
    color: #f87171;
}

.title.good {
    color: #34d399;
}

.bar {
    display: block;
    height: 4px;
    margin-top: 6px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.15);
    overflow: hidden;
}

.bar span {
    display: block;
    height: 100%;
    background: #8ab4f8;
}

.hint {
    margin-top: 4px;
    font-size: 10px;
    opacity: 0.55;
}
</style>
