<template>
    <div v-if="tests.perform" class="fixed right-16 top-1/2 flex -translate-y-1/2 items-center gap-6 font-sans">
        <div class="flex w-64 flex-col gap-3 rounded-[1rem] border border-border bg-bg-base p-4">
            <div class="flex items-center gap-3">
                <span class="grid size-9 place-items-center rounded-full bg-bg-muted text-text-primary">
                    <Wind v-if="tests.perform.kind === 'alcohol'" class="size-4" />
                    <TestTube v-else class="size-4" />
                </span>
                <div class="leading-tight">
                    <h2 class="text-sm font-semibold text-text-primary">
                        {{ tests.perform.kind === "alcohol" ? "Breathalyzer test" : "Drug test" }}
                    </h2>
                    <p class="text-xs text-text-faint">{{ tests.perform.tester }} is testing you.</p>
                </div>
            </div>

            <ol class="flex flex-col gap-1.5 text-xs text-text-muted">
                <template v-if="tests.perform.kind === 'alcohol'">
                    <li class="flex items-start gap-2"><span class="step">1</span><span class="leading-4">Wait for the device to warm up</span></li>
                    <li class="flex items-start gap-2"><span class="step">2</span><span class="leading-4">When <b class="text-text-primary">BLOW</b> flashes, hold the <b class="text-text-primary">mouthpiece</b> for {{ tests.perform.holdSeconds }}s</span></li>
                    <li class="flex items-start gap-2"><span class="step">3</span><span class="leading-4">Wait for the reading</span></li>
                </template>
                <template v-else>
                    <li class="flex items-start gap-2"><span class="step">1</span><span class="leading-4">Hold the <b class="text-text-primary">swab</b> until it is soaked</span></li>
                    <li class="flex items-start gap-2"><span class="step">2</span><span class="leading-4">Wait while the test develops</span></li>
                </template>
            </ol>

            <template v-if="!tests.submitted">
                <div class="flex items-center gap-2">
                    <div class="h-1 flex-1 overflow-hidden rounded-full bg-bg-muted">
                        <div class="h-full bg-text-primary transition-[width] duration-1000 ease-linear" :style="{ width: `${(left / total) * 100}%` }" />
                    </div>
                    <span class="w-8 text-right text-xs tabular-nums text-text-muted">{{ left }}s</span>
                </div>
                <Button variant="outline" size="sm" @click="tests.refuse()">Refuse the test</Button>
            </template>
            <p v-else class="text-xs text-text-faint">Sample taken. Waiting for the result…</p>
        </div>

        <BreathalyzerDevice
            v-if="tests.perform.kind === 'alcohol'"
            interactive
            :hold-seconds="tests.perform.holdSeconds"
            :promille="tests.result?.promille ?? null"
            @done="tests.done()"
        />
        <DrugTestDevice
            v-else
            interactive
            :hold-seconds="tests.perform.holdSeconds"
            :positive="tests.result ? tests.result.positive === true : null"
            @done="tests.done()"
        />
    </div>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, ref, watch } from "vue";
import { TestTube, Wind } from "@lucide/vue";
import { Button } from "@vezironi/veyra-ui";
import BreathalyzerDevice from "@/components/tests/BreathalyzerDevice.vue";
import DrugTestDevice from "@/components/tests/DrugTestDevice.vue";
import { useTestsStore } from "@/stores/tests";

const tests = useTestsStore();
const left = ref(0);
const total = computed(() => (tests.perform ? tests.perform.seconds + tests.perform.holdSeconds : 1));
let timer: ReturnType<typeof setInterval> | undefined;

watch(() => tests.perform, (perform) => {
    clearInterval(timer);
    if (!perform) return;

    left.value = perform.seconds + perform.holdSeconds;
    timer = setInterval(() => {
        left.value = Math.max(0, left.value - 1);
        if (left.value === 0) clearInterval(timer);
    }, 1000);
}, { immediate: true });

onBeforeUnmount(() => clearInterval(timer));
</script>

<style scoped>
.step {
    display: inline-grid;
    place-items: center;
    width: 16px;
    height: 16px;
    flex: none;
    border-radius: 999px;
    background: var(--color-bg-muted);
    color: var(--color-text-primary);
    font-size: 10px;
    font-weight: 700;
}
</style>
