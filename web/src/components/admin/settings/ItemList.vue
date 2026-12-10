<template>
    <aside class="flex w-64 shrink-0 flex-col gap-2">
        <form class="flex gap-2" @submit.prevent="add">
            <div class="flex-1"><Inputs v-model="name" size="sm" placeholder="new_item_name" /></div>
            <Button size="sm" variant="secondary" type="submit" :disabled="!valid"><Plus class="size-4" /></Button>
        </form>
        <p class="text-[11px] text-text-faint">The item must also exist in your inventory.</p>

        <div class="flex flex-col gap-1">
            <button
                v-for="item in items"
                :key="item"
                type="button"
                :class="[
                    'flex items-center gap-2 rounded-lg border px-2.5 py-1.5 text-left text-xs transition-colors',
                    model === item ? 'border-text-faint bg-bg-muted text-text-primary' : 'border-border bg-bg-surface text-text-muted hover:bg-bg-muted',
                ]"
                @click="model = item"
            >
                <span class="min-w-0 flex-1 truncate">{{ item }}</span>
                <span v-if="tag" class="text-[10px] text-text-faint">{{ tag(item) }}</span>
            </button>
        </div>
    </aside>
</template>

<script setup lang="ts">
import { computed, ref } from "vue";
import { Plus } from "@lucide/vue";
import { Button, Inputs } from "@vezironi/veyra-ui";

const props = defineProps<{ items: string[]; tag?: (item: string) => string }>();
const emit = defineEmits<{ add: [name: string] }>();
const model = defineModel<string | null>({ required: true });

const name = ref("");
const valid = computed(() => /^[A-Za-z0-9_]{1,64}$/.test(name.value) && !props.items.includes(name.value));

function add() {
    if (!valid.value) return;
    emit("add", name.value);
    model.value = name.value;
    name.value = "";
}
</script>
