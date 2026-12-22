<template>
    <main :class="['admin-ui panel-enter flex h-225 w-7xl flex-col overflow-hidden rounded-2xl border border-border bg-bg-base', { invisible: admin.previewing }]">
        <header class="flex h-16 shrink-0 items-center gap-4 border-b border-border px-5">
            <div class="min-w-0 leading-tight">
                <h2 class="truncate text-sm font-medium text-text-primary">Addictions</h2>
                <p class="truncate text-xs text-text-faint">Admin panel</p>
            </div>

            <Tabs :model-value="admin.section" :tabs="sections" class="ml-4 w-auto" @update:model-value="selectSection" />

            <div class="ml-auto flex items-center gap-2">
                <Tooltip content="Refresh" side="bottom">
                    <Button variant="secondary" size="sm" class="p-2.5" aria-label="Refresh" @click="admin.refresh()">
                        <RefreshCw class="size-4" />
                    </Button>
                </Tooltip>
                <Tooltip content="Close" side="bottom">
                    <Button variant="secondary" size="sm" class="p-2.5" aria-label="Close" @click="app.close()">
                        <X class="size-4" />
                    </Button>
                </Tooltip>
            </div>
        </header>

        <div class="relative flex min-h-0 flex-1 flex-col">
            <section class="min-h-0 flex-1 overflow-y-auto p-5">
                <component :is="pages[admin.section]" />
            </section>
        </div>
    </main>

    <div v-if="admin.previewing" class="hud-ui fixed inset-x-0 bottom-10 flex justify-center">
        <div class="flex items-center gap-3 rounded-2xl border border-border bg-bg-base/95 py-2 pr-2 pl-4 text-xs text-text-muted">
            <span>Preview</span>
            <span class="font-medium text-text-primary">{{ admin.previewing.label }}</span>
            <span class="tabular-nums text-text-faint">{{ admin.previewing.seconds }}s</span>
            <Button size="sm" variant="outline" @click="admin.stopPreview()"><Square class="size-3" /> Stop</Button>
        </div>
    </div>
</template>

<script setup lang="ts">
import { onMounted, type Component } from "vue";
import { RefreshCw, Square, X } from "@lucide/vue";
import { Button, Tabs, Tooltip } from "@vezironi/veyra-ui";
import AdminDashboard from "@/components/admin/AdminDashboard.vue";
import AdminPlayers from "@/components/admin/AdminPlayers.vue";
import AdminSettings from "@/components/admin/AdminSettings.vue";
import { sections } from "@/components/admin/sections";
import { useAdminStore, type AdminSection } from "@/stores/admin";
import { useAppStore } from "@/stores/app";
import { isNative } from "@/utils/nui";

const admin = useAdminStore();
const app = useAppStore();

const pages: Record<AdminSection, Component> = {
    overview: AdminDashboard,
    players: AdminPlayers,
    settings: AdminSettings,
};

function selectSection(section: string | undefined) {
    if (section) admin.section = section as AdminSection;
}

onMounted(() => {
    if (!isNative) admin.refresh();
});
</script>
