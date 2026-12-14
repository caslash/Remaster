import { PositiveIntPipe } from '@/common/pipes/positive-int.pipe';
import { SearchQueryDto } from '@/tmdb/dto/search-query.dto';
import { TmdbService } from '@/tmdb/tmdb.service';
import { TVDetails } from '@/tmdb/types/tvdetails';
import { TitleResponse } from '@/upc/types/title';
import { CacheInterceptor, CacheTTL } from '@nestjs/cache-manager';
import {
  Controller,
  Get,
  Param,
  Query,
  UseInterceptors,
  ValidationPipe,
} from '@nestjs/common';

@Controller()
export class TmdbController {
  public constructor(private tmdbService: TmdbService) {}

  @Get('search')
  async searchTitle(
    @Query(new ValidationPipe({ transform: true })) query: SearchQueryDto,
  ): Promise<TitleResponse[]> {
    return await this.tmdbService.searchTitle(query.q);
  }

  @Get('titles/tv/:tmdbId')
  @UseInterceptors(CacheInterceptor)
  @CacheTTL(86_400_000)
  async getTVShow(
    @Param('tmdbId', PositiveIntPipe) tmdbId: number,
  ): Promise<TVDetails> {
    return await this.tmdbService.getTVDetails(tmdbId);
  }
}
