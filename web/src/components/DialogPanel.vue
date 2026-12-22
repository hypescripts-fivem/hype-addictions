<template>
    <div class="hud-ui pointer-events-none fixed inset-x-0 flex justify-center px-8 font-sans" :style="{ bottom: `${bottom}px` }">
        <section class="panel-enter pointer-events-auto flex max-w-3xl min-w-96 flex-col divide-y divide-border rounded-2xl border border-border bg-bg-base/95">
            <div class="flex flex-col gap-1 p-4">
                <p class="text-xs text-text-faint">{{ name }}</p>
                <p class="text-sm font-medium text-text-primary">{{ text }}</p>
                <p v-if="error" class="text-xs text-danger">{{ error }}</p>
            </div>
            <div v-if="$slots.default" class="p-3">
                <slot />
            </div>
        </section>
    </div>
</template>

<script setup lang="ts">
import { computed } from "vue";
import { useHudStore } from "@/stores/hud";

defineProps<{ name: string; text: string; error?: string | null }>();

const hud = useHudStore();

// Stays above the addiction bars (AddictionHud: 24px from the bottom, 40px per bar)
const bottom = computed(() => 40 + hud.bars.length * 40);
</script>
