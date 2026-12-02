import Stripe from 'npm:stripe@^22';
import { withSupabase } from 'npm:@supabase/server@^1';

const cryptoProvider = Stripe.createSubtleCryptoProvider();
let cachedStripe: Stripe | null = null;
function getStripe(): Stripe | null {
  const secret = (
    Deno.env.get('STRIPE_SECRET_KEY') ??
    Deno.env.get('STRIPE_PRIVATE_KEY') ??
    ''
  ).trim();
  if (!secret.startsWith('sk_test_')) return null;
  if (!cachedStripe) cachedStripe = new Stripe(secret);
  return cachedStripe;
}

export default {
  fetch: withSupabase({ auth: 'none' }, async (request, ctx) => {
    if (request.method !== 'POST') return new Response('Method not allowed', { status: 405 });
    const stripe = getStripe();
    const webhookSecret = (Deno.env.get('STRIPE_WEBHOOK_SECRET') ?? '').trim();
    if (!stripe || !webhookSecret) {
      return new Response('Webhook not configured', { status: 503 });
    }
    const signature = request.headers.get('stripe-signature') ?? '';
    const body = await request.text();
    let event: Stripe.Event;
    try {
      event = await stripe.webhooks.constructEventAsync(
        body, signature, webhookSecret, undefined, cryptoProvider,
      );
    } catch (_) {
      return new Response('Bad signature', { status: 400 });
    }
    if (event.livemode) return new Response('Test events only', { status: 400 });
    const handled = [
      'payment_intent.succeeded', 'payment_intent.payment_failed',
      'payment_intent.canceled', 'payment_intent.processing', 'charge.refunded',
    ];
    if (!handled.includes(event.type)) {
      return Response.json({ received: true });
    }
    let intent: Stripe.PaymentIntent;
    let status: 'pending' | 'succeeded' | 'failed' | 'refunded';
    if (event.type === 'charge.refunded') {
      const charge = event.data.object as Stripe.Charge;
      if (!charge.payment_intent || charge.amount_refunded !== charge.amount) {
        return Response.json({ received: true });
      }
      intent = await stripe.paymentIntents.retrieve(
        typeof charge.payment_intent === 'string' ? charge.payment_intent : charge.payment_intent.id,
      );
      status = 'refunded';
    } else {
      intent = event.data.object as Stripe.PaymentIntent;
      status = event.type === 'payment_intent.succeeded' ? 'succeeded'
        : event.type === 'payment_intent.payment_failed' || event.type === 'payment_intent.canceled' ? 'failed'
        : 'pending';
    }
    if (intent.currency !== 'mxn' || intent.metadata.attempt_id == null) {
      return new Response('Unknown donation', { status: 400 });
    }
    const { error } = await ctx.supabaseAdmin.rpc('apply_donation_payment_event', {
      p_event_id: event.id,
      p_payment_intent_id: intent.id,
      p_amount_cents: intent.amount,
      p_currency: intent.currency,
      p_status: status,
      p_event_type: event.type,
    });
    if (error) return new Response('Retry later', { status: 500 });
    return Response.json({ received: true });
  }),
};
