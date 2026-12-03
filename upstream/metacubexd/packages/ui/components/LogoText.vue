<script setup lang="ts">
import { computed } from 'vue'

const endpointStore = useEndpointStore()
const hasEndpoint = computed(() => !!endpointStore.currentEndpoint)
</script>

<template>
  <div class="flex min-w-0 items-center gap-2 whitespace-nowrap">
    <NuxtLink :to="hasEndpoint ? '/' : '/setup'" class="flex items-center gap-2 no-underline" aria-label="GID">
      <img :src="'./favicon.svg'" alt="" class="h-7 w-7 rounded-lg" />
      <span class="text-lg font-extrabold tracking-widest text-base-content">G<span class="text-primary">ID</span></span>
    </NuxtLink>
    <a class="text-xs opacity-60 hover:opacity-100" href="./licenses.html" target="_blank" rel="noopener noreferrer" aria-label="Лицензии / Licenses">ⓘ</a>
  </div>
</template>
