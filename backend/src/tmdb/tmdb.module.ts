import { TmdbService } from '@/tmdb/tmdb.service';
import { CacheModule } from '@nestjs/cache-manager';
import { Module } from '@nestjs/common';
import { KeyvCacheableMemory } from 'cacheable';
import { TmdbController } from './tmdb.controller';

@Module({
  imports: [
    CacheModule.register({
      stores: [new KeyvCacheableMemory({ lruSize: 3000 })],
    }),
  ],
  providers: [TmdbService],
  exports: [TmdbService],
  controllers: [TmdbController],
})
export class TmdbModule {}
