<template>
    <div class="hud-ui pointer-events-none fixed bottom-6 left-1/2 flex -translate-x-1/2 flex-col items-start gap-3 font-sans">
        <TransitionGroup name="bar">
            <div v-for="bar in hud.bars" :key="bar.id" class="flex h-7 flex-col items-start justify-between">
                <span class="bar-label text-xs leading-4 font-medium text-white">{{ bar.label }}</span>
                <LevelBar class="bar-track" size="lg" :level="bar.level" :withdrawal="bar.low" />
            </div>
        </TransitionGroup>
    </div>
</template>

<script setup lang="ts">
import LevelBar from "@/components/LevelBar.vue";
import { useHudStore } from "@/stores/hud";

const hud = useHudStore();
</script>

<style scoped>
/* Drawn straight over the game, so the text and the bars need their own contrast */
.bar-label {
    text-shadow: 0 1px 2px rgba(0, 0, 0, 0.6);
}

.bar-track {
    filter: drop-shadow(0 1px 1px rgba(0, 0, 0, 0.4));
}

.bar-enter-active,
.bar-leave-active {
    transition: opacity 0.3s ease;
}

.bar-enter-from,
.bar-leave-to {
    opacity: 0;
}
</style>
