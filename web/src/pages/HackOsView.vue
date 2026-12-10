<template>
    <div v-if="!isNative" class="fixed inset-0 flex items-center justify-center bg-[#050505] pb-10">
        <div class="preview" :style="{ width: `${1280 * scale}px`, height: `${720 * scale}px` }">
            <div :style="{ transform: `scale(${scale})`, transformOrigin: '0 0', width: '1280px', height: '720px' }">
                <HackOsScreen :frame="hackos.sent" />
            </div>
        </div>
    </div>

    <div class="hint" :class="{ shown }">
        <span>{{ hackos.labels.hint }}</span>
        <span class="sep">|</span>
        <span><kbd>ESC</kbd> {{ hackos.labels.leave }}</span>
    </div>
</template>

<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref } from "vue";
import HackOsScreen from "@/components/hackos/HackOsScreen.vue";
import { useHackOsStore } from "@/stores/hackos";
import { isNative } from "@/utils/nui";

const hackos = useHackOsStore();

const scale = ref(1);
function fit() {
    scale.value = Math.min((window.innerWidth - 80) / 1280, (window.innerHeight - 110) / 720, 1.5);
}

const shown = ref(!isNative);
let showTimer: ReturnType<typeof setTimeout> | undefined;

const onKeydown = (event: KeyboardEvent) => hackos.key(event);

onMounted(() => {
    fit();
    window.addEventListener("resize", fit);
    window.addEventListener("keydown", onKeydown);
    if (isNative) showTimer = setTimeout(() => (shown.value = true), 550);
});

onBeforeUnmount(() => {
    clearTimeout(showTimer);
    window.removeEventListener("resize", fit);
    window.removeEventListener("keydown", onKeydown);
});
</script>

<style scoped>
.preview {
    overflow: hidden;
    outline: 1px solid #2a2a2a;
}

.hint {
    position: fixed;
    bottom: 24px;
    left: 50%;
    transform: translateX(-50%);
    display: flex;
    align-items: center;
    gap: 1ch;
    padding: 3px 1ch;
    white-space: nowrap;
    font-family: Consolas, "DejaVu Sans Mono", "Liberation Mono", "JetBrains Mono", "Courier New", monospace;
    font-size: 13px;
    line-height: 18px;
    color: #d3d7cf;
    background: #0c0c0c;
    border: 1px solid #3a3a3a;
    visibility: hidden;
}

.hint.shown {
    visibility: visible;
}

.sep {
    color: #555753;
}

kbd {
    font: inherit;
    padding: 0 0.5ch;
    background: #d3d7cf;
    color: #0c0c0c;
}
</style>
