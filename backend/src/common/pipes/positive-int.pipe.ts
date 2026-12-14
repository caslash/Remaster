import {
  ArgumentMetadata,
  BadRequestException,
  Injectable,
  ParseIntPipe,
} from '@nestjs/common';

@Injectable()
export class PositiveIntPipe extends ParseIntPipe {
  async transform(value: string, metadata: ArgumentMetadata): Promise<number> {
    const val = await super.transform(value, metadata);

    if (val === undefined || val === null || val <= 0) {
      throw new BadRequestException(
        `Validation failed (${metadata.data ?? 'parameter'} must be a positive integer)`,
      );
    }

    return val;
  }
}
