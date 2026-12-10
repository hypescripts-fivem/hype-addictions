<template>
    <div class="fixed bottom-14 left-1/2 w-[78%] max-w-4xl -translate-x-1/2 font-sans">
        <p class="say mb-3 text-center text-[15px] font-semibold text-white">
            <b class="text-[#f5c451]">{{ npc.name }}:</b> {{ npc.busy && sentOffer ? "…" : npc.text }}
        </p>

        <p v-if="npc.error" class="say mb-3 text-center text-[13px] font-medium text-danger">{{ npc.error }}</p>

        <template v-if="!npc.done">
            <form v-if="npc.offer" class="flex items-center justify-center gap-2" @submit.prevent="sendOffer">
                <div class="w-40">
                    <Inputs v-model="amount" type="number" size="sm" :min="1" :placeholder="String(npc.offer.total)" />
                </div>
                <button type="submit" class="option" :disabled="npc.busy || !valid">{{ npc.labels.send }}</button>
                <button type="button" class="option" :disabled="npc.busy" @click="npc.cancelOffer()">{{ npc.labels.back }}</button>
            </form>

            <div v-else class="flex flex-wrap justify-center gap-2">
                <button v-for="option in npc.options" :key="option.id" type="button" class="option" :disabled="npc.busy" @click="npc.choose(option.id)">
                    {{ option.label }}
                </button>
            </div>
        </template>
    </div>
</template>

<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { Inputs } from "@vezironi/veyra-ui";
import { useNpcStore } from "@/stores/npc";

const npc = useNpcStore();
const amount = ref<string | number | undefined>();
const sentOffer = ref(false);

const valid = computed(() => {
    const value = Number(amount.value);
    return Number.isInteger(value) && value > 0;
});

watch(() => npc.offer, (offer) => {
    if (offer) amount.value = undefined;
});

async function sendOffer() {
    if (!valid.value) return;
    sentOffer.value = true;
    await npc.choose("offer", Number(amount.value));
    sentOffer.value = false;
}
</script>

<style scoped>
.say {
    text-shadow: 0 2px 4px #000;
}

.option {
    background: rgba(10, 10, 10, 0.75);
    color: #eee;
    font-size: 13px;
    padding: 6px 12px;
    border-radius: 4px;
    border: 1px solid rgba(255, 255, 255, 0.15);
    cursor: pointer;
    transition: border-color 0.15s, color 0.15s;
}

.option:hover:not(:disabled) {
    border-color: #f5c451;
    color: #f5c451;
}

.option:disabled {
    opacity: 0.5;
    cursor: default;
}
</style>
