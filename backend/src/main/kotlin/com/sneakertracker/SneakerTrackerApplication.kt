package com.sneakertracker

import org.springframework.boot.autoconfigure.SpringBootApplication
import org.springframework.boot.runApplication

@SpringBootApplication
class SneakerTrackerApplication

fun main(args: Array<String>) {
	runApplication<SneakerTrackerApplication>(*args)
}
