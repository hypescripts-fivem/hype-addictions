<template>
    <span class="flex" :class="size === 'lg' ? 'gap-1' : 'gap-0.5'" role="img" :aria-label="`${Math.round(level)}%`">
        <span
            v-for="index in 4"
            :key="index"
            class="overflow-hidden rounded-[1px]"
            :class="size === 'lg' ? 'h-2 w-8 bg-white/25' : 'h-1.5 w-5 bg-bg-muted-active'"
        >
            <span
                class="block h-full origin-left transition-transform duration-300 ease-linear"
                :class="withdrawal ? 'bg-withdrawal' : 'bg-text-primary'"
                :style="{ transform: `scaleX(${fill(index - 1)})` }"
            />
        </span>
    </span>
</template>

<script setup lang="ts">
const props = withDefaults(defineProps<{
    level: number;
    withdrawal?: boolean;
    size?: "sm" | "lg";
}>(), { withdrawal: false, size: "sm" });

function fill(index: number): number {
    return Math.min(25, Math.max(0, props.level - index * 25)) / 25;
}
</script>
