// Print the resource counters macOS keeps for a process, as "name value" lines. Needs no root for one's own processes.
// Energy is what the kernel bills to the process for CPU work; GPU, display and WindowServer are not in it.
#include <libproc.h>
#include <mach/mach_time.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>

int main(int argc, char **argv) {
    struct rusage_info_v6 r;
    if (argc != 2 || proc_pid_rusage(atoi(argv[1]), RUSAGE_INFO_V6, (rusage_info_t *)&r)) {
        perror("proc_pid_rusage");
        return 1;
    }
    mach_timebase_info_data_t tb;
    mach_timebase_info(&tb); // the times are in mach ticks
    double ns = (double)tb.numer / tb.denom;
    printf("wall_ns %.0f\n", mach_absolute_time() * ns);
    printf("cpu_ns %.0f\n", (r.ri_user_time + r.ri_system_time) * ns);
    printf("p_core_cpu_ns %.0f\n", (r.ri_user_ptime + r.ri_system_ptime) * ns);
    printf("energy_nj %llu\n", r.ri_energy_nj);
    printf("instructions %llu\n", r.ri_instructions);
    printf("cycles %llu\n", r.ri_cycles);
    printf("footprint_bytes %llu\n", r.ri_phys_footprint);
    printf("peak_footprint_bytes %llu\n", r.ri_lifetime_max_phys_footprint);
    printf("resident_bytes %llu\n", r.ri_resident_size);
    return 0;
}
