<template>
    <main class="flex w-[26rem] flex-col overflow-hidden rounded-[1rem] border border-border bg-bg-base">
        <header class="flex h-14 items-center gap-3 border-b border-border px-5">
            <Store class="size-4 text-text-muted" />
            <h2 class="text-sm font-semibold text-text-primary">{{ shop.data.title }}</h2>
            <Button variant="secondary" size="sm" class="ml-auto" @click="app.close()">
                <X class="size-4" />
            </Button>
        </header>

        <section class="flex max-h-[28rem] flex-col gap-2 overflow-y-auto p-4">
            <EmptyState v-if="!shop.data.items.length" title="Nothing for sale" :icon="PackageOpen" />

            <div
                v-for="row in shop.data.items"
                :key="row.item"
                class="flex items-center gap-3 rounded-xl border border-border bg-bg-surface px-3 py-2.5"
            >
                <div class="min-w-0 flex-1 leading-tight">
                    <p class="truncate text-sm font-medium text-text-primary">{{ row.label }}</p>
                    <p class="text-xs tabular-nums text-text-faint">{{ shop.data.currency }}{{ row.price }}</p>
                </div>

                <div class="w-16">
                    <Inputs
                        type="number"
                        size="sm"
                        :min="1"
                        :max="10"
                        :model-value="amounts[row.item] ?? 1"
                        @update:model-value="setAmount(row.item, $event)"
                    />
                </div>

                <Button size="sm" :disabled="shop.buying !== null" @click="shop.buy(row.item, amounts[row.item] ?? 1)">
                    {{ shop.data.currency }}{{ row.price * (amounts[row.item] ?? 1) }}
                </Button>
            </div>
        </section>

        <p v-if="shop.error" class="border-t border-border px-5 py-3 text-xs text-danger">{{ shop.error }}</p>
    </main>
</template>

<script setup lang="ts">
import { reactive } from "vue";
import { PackageOpen, Store, X } from "@lucide/vue";
import { Button, EmptyState, Inputs } from "@vezironi/veyra-ui";
import { useAppStore } from "@/stores/app";
import { useShopStore } from "@/stores/shop";

const app = useAppStore();
const shop = useShopStore();
const amounts = reactive<Record<string, number>>({});

function setAmount(item: string, value: string | number | undefined) {
    const amount = Math.round(Number(value));
    amounts[item] = Number.isFinite(amount) ? Math.min(10, Math.max(1, amount)) : 1;
}
</script>
