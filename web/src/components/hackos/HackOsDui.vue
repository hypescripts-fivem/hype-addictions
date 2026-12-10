<template>
    <div class="dui">
        <div class="stage" :style="{ transform: `scale(${scaleX}, ${scaleY})` }">
            <HackOsScreen :frame="frame" :station="station" />
        </div>
    </div>
</template>

<script setup lang="ts">
import { onBeforeUnmount, onMounted, shallowRef, ref } from "vue";
import HackOsScreen from "./HackOsScreen.vue";
import { normalizeFrame, type HackOsFrame } from "./frame";
import { onNuiMessage } from "@/utils/nui";

const frame = shallowRef<HackOsFrame | null>(null);
const station = ref("");

onNuiMessage("hackos:frame", (payload) => {
    const next = normalizeFrame(payload);
    if (next) frame.value = next;
});

onNuiMessage("hackos:idle", (payload) => {
    frame.value = null;
    if (payload && typeof payload === "object" && typeof payload.station === "string") station.value = payload.station;
});

const scaleX = ref(1);
const scaleY = ref(1);
function fit() {
    scaleX.value = (window.innerWidth || 1280) / 1280;
    scaleY.value = (window.innerHeight || 720) / 720;
}

onMounted(() => {
    fit();
    window.addEventListener("resize", fit);
    for (const el of [document.documentElement, document.body]) {
        el.style.background = "#0c0c0c";
        el.style.overflow = "hidden";
        el.style.margin = "0";
    }
});

onBeforeUnmount(() => window.removeEventListener("resize", fit));
</script>

<style scoped>
.dui {
    position: fixed;
    inset: 0;
    overflow: hidden;
    background: #0c0c0c;
}

.stage {
    position: absolute;
    left: 0;
    top: 0;
    width: 1280px;
    height: 720px;
    transform-origin: 0 0;
}
</style>
