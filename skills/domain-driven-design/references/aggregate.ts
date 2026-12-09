export class DomainError extends Error {
  constructor(public readonly code: string, message: string) {
    super(message);
  }
}

export type SubscriptionStatus = 'trial' | 'active' | 'expired' | 'cancelled';

type SubscriptionProps = {
  id: string;
  accountId: string;
  status: SubscriptionStatus;
  trialEndsAt: Date;
  cancelledAt: Date | null;
};

export class Subscription {
  private constructor(private props: SubscriptionProps) {}

  static startTrial(input: { id: string; accountId: string; now: Date; trialDays: number }): Subscription {
    if (input.trialDays <= 0) {
      throw new DomainError('SUBSCRIPTION_INVALID_TRIAL', 'Trial precisa de ao menos um dia');
    }
    const trialEndsAt = new Date(input.now.getTime() + input.trialDays * 86_400_000);
    return new Subscription({
      id: input.id,
      accountId: input.accountId,
      status: 'trial',
      trialEndsAt,
      cancelledAt: null,
    });
  }

  static restore(props: SubscriptionProps): Subscription {
    return new Subscription({ ...props });
  }

  activate(): void {
    if (this.props.status === 'cancelled') {
      throw new DomainError('SUBSCRIPTION_ALREADY_CANCELLED', 'Assinatura cancelada não pode ser ativada');
    }
    this.props.status = 'active';
  }

  expireIfTrialEnded(now: Date): void {
    if (this.props.status === 'trial' && now >= this.props.trialEndsAt) {
      this.props.status = 'expired';
    }
  }

  cancel(now: Date): void {
    if (this.props.status === 'cancelled') {
      throw new DomainError('SUBSCRIPTION_ALREADY_CANCELLED', 'Assinatura já cancelada');
    }
    this.props.status = 'cancelled';
    this.props.cancelledAt = now;
  }

  get id(): string {
    return this.props.id;
  }

  get status(): SubscriptionStatus {
    return this.props.status;
  }

  toSnapshot(): Readonly<SubscriptionProps> {
    return { ...this.props };
  }
}

export interface Clock {
  now(): Date;
}

export interface SubscriptionRepository {
  findById(id: string): Promise<Subscription | null>;
  save(subscription: Subscription): Promise<void>;
}

export class CancelSubscriptionUseCase {
  constructor(
    private readonly subscriptions: SubscriptionRepository,
    private readonly clock: Clock,
  ) {}

  async execute(subscriptionId: string): Promise<void> {
    const subscription = await this.subscriptions.findById(subscriptionId);
    if (!subscription) {
      throw new DomainError('SUBSCRIPTION_NOT_FOUND', 'Assinatura não encontrada');
    }
    subscription.cancel(this.clock.now());
    await this.subscriptions.save(subscription);
  }
}
