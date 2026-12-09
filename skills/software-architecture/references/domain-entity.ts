export class DomainError extends Error {
  constructor(public readonly code: string, message: string) {
    super(message);
  }
}

export class Email {
  private constructor(public readonly value: string) {}

  static create(raw: string): Email {
    const value = raw.trim().toLowerCase();
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(value)) {
      throw new DomainError('EMAIL_INVALID', 'E-mail inválido');
    }
    return new Email(value);
  }

  static restore(value: string): Email {
    return new Email(value);
  }
}

type UserProps = { id: string; email: Email; name: string; createdAt: Date };

export class User {
  private constructor(private props: UserProps) {}

  static create(input: { id: string; email: Email; name: string; now: Date }): User {
    const name = input.name.trim();
    if (name.length === 0) {
      throw new DomainError('USER_NAME_REQUIRED', 'Nome é obrigatório');
    }
    return new User({ id: input.id, email: input.email, name, createdAt: input.now });
  }

  static restore(props: UserProps): User {
    return new User({ ...props });
  }

  rename(name: string): void {
    const trimmed = name.trim();
    if (trimmed.length === 0) {
      throw new DomainError('USER_NAME_REQUIRED', 'Nome é obrigatório');
    }
    this.props.name = trimmed;
  }

  get id(): string {
    return this.props.id;
  }

  get email(): Email {
    return this.props.email;
  }

  get name(): string {
    return this.props.name;
  }
}
