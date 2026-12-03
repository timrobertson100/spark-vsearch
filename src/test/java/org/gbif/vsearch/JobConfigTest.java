package org.gbif.vsearch;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import java.util.List;
import org.junit.jupiter.api.Test;

class JobConfigTest {

  @Test
  void defaults() {
    JobConfig c =
        JobConfig.parse(
            new String[] {
              "--target-table",
              "prod_b.hits",
              "--udb",
              "hdfs:///refs/gbif_dna_taxonomy_annotation.udb"
            });
    assertEquals("iceberg.test.occurrence_dna_derived_data", c.sourceTable);
    assertEquals("gbif_dna_taxonomy_annotation.udb", c.udbVersion);
    assertEquals(16, c.partitions);
    assertEquals(24, c.threads);
    assertEquals(
        List.of(
            "--id",
            "1.0",
            "--query_cov",
            "0.75",
            "--n_mismatch",
            "--maxaccepts",
            "100",
            "--maxrejects",
            "100",
            "--maxhits",
            "10"),
        c.vsearchArgs);
  }

  @Test
  void rejectsReservedVsearchFlags() {
    assertThrows(
        IllegalArgumentException.class,
        () ->
            JobConfig.parse(
                new String[] {
                  "--target-table", "t", "--udb", "u", "--vsearch-args", "--id 0.97 --threads 8"
                }));
  }

  @Test
  void rejectsUnknownAndMissing() {
    assertThrows(
        IllegalArgumentException.class,
        () ->
            JobConfig.parse(
                new String[] {"--target-table", "t", "--udb", "u", "--partitons", "10"}));
    assertThrows(
        IllegalArgumentException.class, () -> JobConfig.parse(new String[] {"--udb", "u"}));
  }
}
