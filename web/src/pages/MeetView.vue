<template>
    <div class="fixed bottom-14 left-1/2 w-[78%] max-w-4xl -translate-x-1/2 font-sans">
        <p class="say mb-3 text-center text-[15px] font-semibold text-white">
            <b class="text-[#f5c451]">{{ meet.name }}:</b> {{ meet.thinking ? "…" : meet.text }}
        </p>

        <p v-if="meet.error" class="say mb-3 text-center text-[13px] font-medium text-danger">{{ meet.error }}</p>

        <div v-if="meet.done" />

        <div v-else-if="!offering" class="flex flex-wrap justify-center gap-2">
            <button type="button" class="option" :disabled="meet.busy" @click="meet.pay()">
                {{ meet.labels.pay }} ({{ meet.currency }}{{ meet.total }})
            </button>
            <button type="button" class="option" :disabled="meet.busy" @click="startOffer">{{ meet.labels.offer }}</button>
            <template v-for="topic in topics" :key="topic">
                <button v-if="!meet.asked[topic]" type="button" class="option" :disabled="meet.busy" @click="meet.ask(topic)">
                    {{ meet.labels[topic] }}
                </button>
            </template>
            <button type="button" class="option" :disabled="meet.busy" @click="meet.leave()">{{ meet.labels.leave }}</button>
        </div>

        <form v-else class="flex items-center justify-center gap-2" @submit.prevent="sendOffer">
            <div class="w-40">
                <Inputs v-model="amount" type="number" size="sm" :min="1" :placeholder="String(meet.total)" />
            </div>
            <button type="submit" class="option" :disabled="meet.busy || !valid">{{ meet.labels.send }}</button>
            <button type="button" class="option" :disabled="meet.busy" @click="offering = false">{{ meet.labels.back }}</button>
        </form>
    </div>
</template>

<script setup lang="ts">
import { computed, ref } from "vue";
import { Inputs } from "@vezironi/veyra-ui";
import { useMeetStore, type MeetTopic } from "@/stores/meet";

const meet = useMeetStore();
const topics: Exclude<MeetTopic, "offer">[] = ["goods", "safe", "talk"];
const offering = ref(false);
const amount = ref<string | number | undefined>();

const valid = computed(() => {
    const value = Number(amount.value);
    return Number.isInteger(value) && value > 0;
});

async function startOffer() {
    if (!(await meet.ask("offer"))) return;
    amount.value = undefined;
    offering.value = true;
}

async function sendOffer() {
    if (!valid.value) return;
    if (await meet.offer(Number(amount.value))) offering.value = false;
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
