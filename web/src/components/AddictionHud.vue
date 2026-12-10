<template>
    <div class="pointer-events-none fixed bottom-[18px] left-1/2 flex -translate-x-1/2 flex-col items-start gap-[10px]">
        <TransitionGroup name="bar">
            <div v-for="bar in hud.bars" :key="bar.id" class="flex flex-col items-start gap-[4px]">
                <span class="bar-label text-[10px] font-semibold uppercase tracking-[1.5px] text-white/85">{{ bar.label }}</span>
                <div class="flex gap-[5px]">
                    <div
                        v-for="index in 4"
                        :key="index"
                        class="segment h-[7px] w-[30px] overflow-hidden rounded-[1px] bg-white/[.22]"
                    >
                        <i class="block h-full bg-white" :style="{ width: `${fill(bar.level, index - 1)}%` }" />
                    </div>
                </div>
            </div>
        </TransitionGroup>
    </div>
</template>

<script setup lang="ts">
import { useHudStore } from "@/stores/hud";

const hud = useHudStore();

function fill(level: number, index: number): number {
    return Math.min(25, Math.max(0, level - index * 25)) * 4;
}
</script>

<style scoped>
.bar-label {
    text-shadow: 0 1px 2px rgba(0, 0, 0, 0.6);
}

.segment {
    box-shadow: 0 1px 2px rgba(0, 0, 0, 0.25);
}

.segment i {
    transition: width 0.4s linear;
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
