package com.sneakertracker

import org.junit.jupiter.api.Test
import org.springframework.boot.test.context.SpringBootTest
import org.springframework.context.annotation.Import

/**
 * Sobe o contexto inteiro contra um Postgres real (Testcontainers):
 * valida que as migrations do Flyway rodam e a aplicação inicializa.
 */
@Import(TestcontainersConfiguration::class)
@SpringBootTest
class SneakerTrackerApplicationTests {

    @Test
    fun contextLoads() {
    }
}
