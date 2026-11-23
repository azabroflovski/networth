<script setup lang="ts">
import { ref } from "vue";
import { locale } from "@/lib/i18n";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiBadge from "@/ui/UiBadge.vue";
import UiCombobox, { type Option } from "@/ui/UiCombobox.vue";
import UiDialog from "@/ui/UiDialog.vue";
import UiTextField from "@/ui/UiTextField.vue";

const categories: Option[] = [
  { value: "food", label: "Еда", group: "Расходы" },
  { value: "groceries", label: "Еда · Продукты", group: "Расходы" },
  { value: "transport", label: "Транспорт", group: "Расходы" },
  { value: "housing", label: "Жильё", group: "Расходы" },
  { value: "health", label: "Здоровье", group: "Расходы" },
  { value: "salary", label: "Зарплата", group: "Доходы" },
];
const accounts: Option[] = [
  { value: "card", label: "Карта Uzcard", hint: "12 480 000.00 UZS" },
  { value: "cash", label: "Наличные", hint: "1 350 000.00 UZS" },
  { value: "credit", label: "Кредитка", hint: "−1 099 500.00 UZS" },
];

const description = ref("");
const category = ref<string | null>(null);
const account = ref<string | null>("card");
const amount = ref<string | null>(null);
const jpy = ref<string | null>(null);
const dialog = ref(false);
</script>

<template>
  <main class="kit">
    <header class="kit-head">
      <h1>UI</h1>
      <UiButton variant="quiet" @click="locale = locale === 'ru' ? 'en' : 'ru'">
        {{ locale }}
      </UiButton>
    </header>

    <section>
      <h2>Строка ввода</h2>
      <form class="entry" @submit.prevent>
        <UiTextField v-model="description" placeholder="Описание" />
        <UiCombobox v-model="category" :options="categories" placeholder="Категория" />
        <UiCombobox v-model="account" :options="accounts" placeholder="Счёт" />
        <UiAmountField v-model="amount" :exponent="2" currency="UZS" placeholder="0" />
      </form>
      <p class="state num">
        description={{ JSON.stringify(description) }} category={{ category }} account={{
          account
        }}
        amount={{ JSON.stringify(amount) }}
      </p>
    </section>

    <section>
      <h2>Сумма</h2>
      <div class="row">
        <label>USD, 2 знака <UiAmountField v-model="amount" :exponent="2" currency="USD" /></label>
        <label>JPY, 0 знаков <UiAmountField v-model="jpy" :exponent="0" currency="JPY" /></label>
      </div>
      <p class="note">
        Попробуйте: <span class="num">200 000</span>, <span class="num">120+35</span>,
        <span class="num">1,5</span> для JPY.
      </p>
    </section>

    <section>
      <h2>Кнопки</h2>
      <div class="row">
        <UiButton variant="primary">Сохранить <kbd>Enter</kbd></UiButton>
        <UiButton>Отмена</UiButton>
        <UiButton variant="danger">Удалить</UiButton>
        <UiButton variant="quiet">+ Счёт</UiButton>
        <UiButton disabled>Недоступно</UiButton>
      </div>
    </section>

    <section>
      <h2>Бейдж</h2>
      <p class="note">
        Ненажимаемая метка состояния или свойства. Спокойная уточняет текст рядом, заметная выделяет
        один пункт среди соседних. Не тег (#имя — данные пользователя) и не чип (это кнопка).
      </p>
      <div class="row">
        <UiBadge>долг</UiBadge>
        <UiBadge>3</UiBadge>
        <UiBadge variant="strong">рекомендуем</UiBadge>
        <UiBadge variant="strong">Это устройство</UiBadge>
      </div>
    </section>

    <section>
      <h2>Диалог</h2>
      <UiButton @click="dialog = true">Пригласить участника</UiButton>
      <UiDialog v-model:open="dialog" title="Пригласить участника">
        <form class="dialog-form" @submit.prevent="dialog = false">
          <UiTextField placeholder="email@example.com" type="email" />
          <UiButton type="submit" variant="primary">Пригласить</UiButton>
        </form>
      </UiDialog>
    </section>
  </main>
</template>

<style scoped>
.kit {
  max-width: 1200px;
  margin: 0 auto;
  padding: var(--space-5) var(--space-4);
  display: flex;
  flex-direction: column;
  gap: var(--space-6);
}
.kit-head {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-3);
}
.kit-head h1 {
  margin-right: auto;
}
h1 {
  margin: 0;
  font-size: var(--text-lg);
}
h2 {
  margin: 0 0 var(--space-3);
  font-size: var(--text-sm);
  font-weight: 500;
  text-transform: uppercase;
  letter-spacing: 0.06em;
  color: var(--muted);
}
.entry {
  display: grid;
  grid-template-columns: minmax(0, 1.6fr) minmax(0, 1fr) minmax(0, 1fr) 140px;
  gap: var(--space-2);
}
.row {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-3);
  align-items: end;
}
label {
  display: grid;
  gap: var(--space-1);
  width: 180px;
  color: var(--muted);
  font-size: var(--text-sm);
}
.state,
.note {
  margin: var(--space-2) 0 0;
  color: var(--muted);
  font-size: var(--text-sm);
}
.state {
  white-space: normal;
}
.dialog-form {
  display: flex;
  gap: var(--space-2);
}
</style>
