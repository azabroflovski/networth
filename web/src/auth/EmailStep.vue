<script setup lang="ts">
import { PhEye, PhEyeSlash } from "@phosphor-icons/vue";
import { ref } from "vue";
import { t } from "@/lib/i18n";
import UiButton from "@/ui/UiButton.vue";
import UiField from "@/ui/UiField.vue";
import UiTextField from "@/ui/UiTextField.vue";

// The first step: the email, and the password when signing in by it (the
// way in is switched under the button, by the page).
defineProps<{ error?: string }>();
const email = defineModel<string>("email", { required: true });
const password = defineModel<string>("password", { required: true });
const withPassword = defineModel<boolean>("withPassword", { required: true });
const visible = ref(false);
</script>

<template>
  <UiField :label="t('auth.email')" :error="error">
    <UiTextField
      v-model="email"
      type="email"
      autocomplete="email"
      spellcheck="false"
      :enterkeyhint="withPassword ? undefined : 'go'"
      :placeholder="t('auth.email_placeholder')"
      :invalid="!!error"
    />
  </UiField>

  <UiField v-if="withPassword" :label="t('auth.password')">
    <span class="secret">
      <UiTextField
        v-model="password"
        class="secret-input"
        :type="visible ? 'text' : 'password'"
        autocomplete="current-password"
        enterkeyhint="go"
        :placeholder="t('auth.password_placeholder')"
      />
      <UiButton
        icon
        size="sm"
        class="eye"
        :aria-label="visible ? t('auth.hide_password') : t('auth.show_password')"
        v-tip="visible ? t('auth.hide_password') : t('auth.show_password')"
        @click="visible = !visible"
      >
        <PhEyeSlash v-if="visible" />
        <PhEye v-else />
      </UiButton>
    </span>
  </UiField>
</template>

<style scoped>
.secret {
  position: relative;
  display: block;
}
.secret-input {
  padding-right: 36px;
}
/* In the field, at its end: placed here, its look is UiButton's. */
.eye {
  position: absolute;
  top: 50%;
  right: 4px;
  translate: 0 -50%;
}
</style>
