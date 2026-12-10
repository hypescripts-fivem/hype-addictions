<template>
    <main :class="['flex h-225 w-7xl overflow-hidden rounded-[1rem] border border-border bg-bg-base', { invisible: admin.previewing }]">
        <PanelSidebar v-model="admin.section" :icon="ShieldCheck" :sections="sections" />

        <div class="relative flex min-w-0 flex-1 flex-col">
            <header class="flex h-16 shrink-0 items-center gap-4 border-b border-border px-5">
                <div class="leading-tight">
                    <h2 class="text-sm font-semibold text-text-primary">{{ current.label }}</h2>
                    <p class="text-xs text-text-faint">{{ current.description }}</p>
                </div>

                <div class="ml-auto flex items-center gap-4">
                    <Button variant="outline" size="sm" @click="admin.refresh()">
                        <RefreshCw class="size-3.5" /> Refresh
                    </Button>

                    <Separator orientation="vertical" class="h-8" />

                    <span class="inline-flex items-center gap-1.5 rounded-full border border-border bg-bg-muted px-2.5 py-1 text-xs font-medium text-text-primary">
                        <ShieldCheck class="size-3.5" />
                        Admin
                    </span>
                </div>
            </header>

            <section class="min-h-0 flex-1 overflow-y-auto p-5">
                <component :is="pages[admin.section]" />
            </section>
        </div>
    </main>

    <div v-if="admin.previewing" class="fixed inset-x-0 bottom-10 flex justify-center">
        <div class="flex items-center gap-3 rounded-full border border-border bg-bg-base/90 py-2 pr-2 pl-4 text-xs text-text-primary shadow-lg">
            <span class="size-2 animate-pulse rounded-full bg-danger" />
            <span>Preview: <b>{{ admin.previewing.label }}</b></span>
            <span class="text-text-faint">{{ admin.previewing.seconds }}s</span>
            <Button size="sm" variant="outline" @click="admin.stopPreview()"><Square class="size-3" /> Stop</Button>
        </div>
    </div>
</template>

<script setup lang="ts">
import { computed, onMounted, type Component } from "vue";
import { RefreshCw, ShieldCheck, Square } from "@lucide/vue";
import { Button, Separator } from "@vezironi/veyra-ui";
import PanelSidebar from "@/components/PanelSidebar.vue";
import AdminDashboard from "@/components/admin/AdminDashboard.vue";
import AdminPlayers from "@/components/admin/AdminPlayers.vue";
import AdminSettings from "@/components/admin/AdminSettings.vue";
import { sections } from "@/components/admin/sections";
import { useAdminStore, type AdminSection } from "@/stores/admin";
import { isNative } from "@/utils/nui";

const admin = useAdminStore();

const pages: Record<AdminSection, Component> = {
    overview: AdminDashboard,
    players: AdminPlayers,
    settings: AdminSettings,
};

const current = computed(() => sections.find((section) => section.value === admin.section)!);

onMounted(() => {
    if (!isNative) admin.refresh();
});
</script>
