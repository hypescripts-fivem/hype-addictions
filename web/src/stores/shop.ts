import { defineStore } from "pinia";
import { ref } from "vue";
import { asList, fetchNui, isNative, onNuiMessage } from "@/utils/nui";
import { useAppStore } from "@/stores/app";

export interface ShopItem {
    item: string;
    label: string;
    price: number;
}

export interface ShopData {
    shop: string;
    title: string;
    currency: string;
    items: ShopItem[];
}

const mock: ShopData = {
    shop: "liquor",
    title: "Liquor Store",
    currency: "$",
    items: [
        { item: "hype_beer", label: "Beer", price: 15 },
        { item: "hype_wine", label: "Wine", price: 40 },
        { item: "hype_whiskey", label: "Whiskey", price: 60 },
        { item: "hype_vodka", label: "Vodka", price: 55 },
    ],
};

export const useShopStore = defineStore("shop", () => {
    const data = ref<ShopData>(mock);
    const buying = ref<string | null>(null);
    const error = ref<string | null>(null);

    onNuiMessage("shop:open", (payload) => {
        data.value = { ...payload, items: asList<ShopItem>(payload?.items) };
        error.value = null;
        useAppStore().open("shop");
    });

    onNuiMessage("shop:close", () => {
        const app = useAppStore();
        if (app.view === "shop") app.view = "none";
    });

    async function buy(item: string, amount: number) {
        buying.value = item;
        error.value = null;

        const response = await fetchNui("shop:buy", { item, amount }, isNative ? undefined : {});
        buying.value = null;

        if (!response.success) error.value = response.error ?? "Purchase failed.";
    }

    return { data, buying, error, buy };
});
