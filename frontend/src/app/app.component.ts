import { Component } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { createClient } from '@supabase/supabase-js';
import { environment } from '../environments/environment';

@Component({
  selector: 'app-root',
  standalone: true,
  imports: [CommonModule, FormsModule],
  templateUrl: './app.component.html'
})
export class AppComponent {

  supabase = createClient(
    environment.supabaseUrl,
    environment.supabaseKey
  );

  email = '';
  password = '';
  user: any = null;
  role = '';
  page = 'events';

  events: any[] = [];
  tickets: any[] = [];
  orders: any[] = [];
  selectedEvent: any = null;
  order: any = null;
  summary: any = null;

  error = '';
  message = '';
  busy = false;

  async api(path: string, method = 'GET', body?: any) {

    const { data } = await this.supabase.auth.getSession();

    const response = await fetch(
      environment.apiUrl + path,
      {
        method,
        headers: {
          'Authorization':
            'Bearer ' + data.session?.access_token,
          'Content-Type': 'application/json'
        },
        body: body === undefined
          ? undefined
          : JSON.stringify(body)
      }
    );

    if (!response.ok) {
      throw new Error(
        'HTTP ' + response.status + ': ' +
        await response.text()
      );
    }

    const text = await response.text();
    return text ? JSON.parse(text) : null;
  }

  async run(action: () => Promise<void>) {

    if (this.busy) return;

    this.error = '';
    this.message = '';
    this.busy = true;

    try {
      await action();
    } catch (e: any) {
      this.error = e.message;
    } finally {
      this.busy = false;
    }
  }

  async login() {

    await this.run(async () => {

      const { data, error } =
        await this.supabase.auth.signInWithPassword({
          email: this.email,
          password: this.password
        });

      if (error) throw error;

      this.user = data.user;
      this.role =
        data.user?.app_metadata['eventhub_role'] || '';

      this.password = '';

      if (this.role === 'ADMIN') {
        this.page = 'admin';
        this.summary = await this.api('/dashboard/summary');
      } else {
        this.page = 'events';
        this.events = await this.api('/events');
      }
    });
  }

  async logout() {

    await this.run(async () => {

      const { error } = await this.supabase.auth.signOut();
      if (error) throw error;

      this.user = null;
      this.role = '';
      this.order = null;
      this.orders = [];
      this.events = [];
      this.tickets = [];
      this.summary = null;
      this.selectedEvent = null;
      this.page = 'events';
    });
  }

  async loadEvents() {

    await this.run(async () => {
      this.page = 'events';
      this.events = await this.api('/events');
    });
  }

  async selectEvent(event: any) {

    await this.run(async () => {
      this.selectedEvent = event;
      this.order = null;
      this.tickets = await this.api(
        '/events/' + event.id + '/ticket-types'
      );
      this.page = 'details';
    });
  }

  async reserve(ticket: any) {

    if (this.order || this.role !== 'ATTENDEE') return;

    await this.run(async () => {

      this.order = await this.api('/orders', 'POST', {
        attendeeId: this.user.id,
        eventId: this.selectedEvent.id,
        items: [
          {
            ticketTypeId: ticket.id,
            quantity: 1
          }
        ]
      });

      this.message = 'Reservation created successfully';
    });
  }

  async pay() {

    if (!this.order?.id || this.role !== 'ATTENDEE') return;

    if (['CONFIRMED', 'FAILED', 'PAYMENT_PENDING',
         'PAYMENT_UNKNOWN'].includes(this.order.status)) return;

    await this.run(async () => {

      const id = this.order.id;

      await this.api('/orders/' + id + '/pay', 'POST', {});

      for (let i = 0; i < 15; i++) {

        this.order = await this.api('/orders/' + id);

        if (['CONFIRMED', 'FAILED', 'PAYMENT_UNKNOWN']
            .includes(this.order.status)) {
          break;
        }

        await new Promise(r => setTimeout(r, 2000));
      }

      this.message = 'Order status: ' + this.order.status;
    });
  }

  async refreshOrder() {

    await this.run(async () => {
      this.order = await this.api('/orders/' + this.order.id);
    });
  }

  async loadOrders() {

    await this.run(async () => {
      this.page = 'orders';
      this.orders = await this.api(
        '/dashboard/attendees/' + this.user.id + '/orders'
      );
    });
  }

  async download(orderId: string) {

    await this.run(async () => {

      const path =
        this.user.id + '/' + orderId + '/ticket.pdf';

      const { data, error } = await this.supabase.storage
        .from('tickets')
        .download(path);

      if (error) throw error;

      const url = URL.createObjectURL(data);
      const a = document.createElement('a');

      a.href = url;
      a.download = 'eventhub-' + orderId + '.pdf';
      a.click();

      setTimeout(() => URL.revokeObjectURL(url), 1000);
    });
  }

  async loadAdmin() {

    await this.run(async () => {
      this.page = 'admin';
      this.summary = await this.api('/dashboard/summary');
    });
  }
}
