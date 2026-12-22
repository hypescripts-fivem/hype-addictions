<template>
    <DialogPanel :name="meet.name" :text="meet.thinking ? '…' : meet.text" :error="meet.error">
        <template v-if="!meet.done" #default>
            <div v-if="!offering" class="flex flex-wrap gap-2">
                <Button variant="solid" size="sm" class="tabular-nums" :disabled="meet.busy" @click="meet.pay()">
                    {{ meet.labels.pay }} {{ meet.currency }}{{ meet.total }}
                </Button>
                <Button size="sm" :disabled="meet.busy" @click="startOffer">{{ meet.labels.offer }}</Button>
                <template v-for="topic in topics" :key="topic">
                    <Button v-if="!meet.asked[topic]" size="sm" :disabled="meet.busy" @click="meet.ask(topic)">
                        {{ meet.labels[topic] }}
                    </Button>
                </template>
                <Button variant="secondary" size="sm" :disabled="meet.busy" @click="meet.leave()">{{ meet.labels.leave }}</Button>
            </div>

            <form v-else class="flex items-center gap-2" @submit.prevent="sendOffer">
                <div class="w-40">
                    <Inputs v-model="amount" type="number" size="sm" :min="1" :placeholder="String(meet.total)" :aria-label="meet.labels.send" />
                </div>
                <Button type="submit" variant="solid" size="sm" :disabled="meet.busy || !valid">{{ meet.labels.send }}</Button>
                <Button variant="secondary" size="sm" :disabled="meet.busy" @click="offering = false">{{ meet.labels.back }}</Button>
            </form>
        </template>
    </DialogPanel>
</template>

<script setup lang="ts">
import { computed, ref } from "vue";
import { Button, Inputs } from "@vezironi/veyra-ui";
import DialogPanel from "@/components/DialogPanel.vue";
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
