import type { Component } from "vue";
import { LayoutDashboard, Settings, Users } from "@lucide/vue";
import type { AdminSection } from "@/stores/admin";

export const sections: { value: AdminSection; label: string; icon: Component }[] = [
    { value: "overview", label: "Overview", icon: LayoutDashboard },
    { value: "players", label: "Players", icon: Users },
    { value: "settings", label: "Settings", icon: Settings },
];
