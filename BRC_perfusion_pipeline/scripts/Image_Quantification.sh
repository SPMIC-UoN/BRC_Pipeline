#!/bin/bash
# Last update: 26/11/2026

# Authors: Stefan Pszczolkowski, Ali-Reza Mohammadi-Nejad, & Stamatios N Sotiropoulos
#
# Copyright 2018 University of Nottingham
#
# CBF quantification, ASL to structural registration, standard space output and (optionally)
# motion correction and BASIL partial volume correction, all performed by oxford_asl using
# the outputs of the BRC structural pipeline.
#
set -e

source $BRC_GLOBAL_SCR/log.shlib  # Logging related functions

# function for parsing options
getopt1()
{
    local sopt="$1"
    shift 1
    local fn
    for fn in "$@" ; do
        case "$fn" in
            "${sopt}"=*) printf '%s\n' "${fn#*=}"; return 0 ;;
        esac
    done
}

# parse arguments
Inputasl=`getopt1 "--inputasl" $@`
InputM0=`getopt1 "--inputm0" $@`
OutDir=`getopt1 "--outdir" $@`
WD=`getopt1 "--workingdir" $@`
T1=`getopt1 "--t1" $@`
T1brain=`getopt1 "--t1brain" $@`
SinChanT1Folder=`getopt1 "--sinchanfolder" $@`
biasT1Folder=`getopt1 "--biast1folder" $@`
T1w2StdWarp=`getopt1 "--t12std" $@`
ASLType=`getopt1 "--asltype" $@`
PLDs=`getopt1 "--plds" $@`
TIs=`getopt1 "--tis" $@`
Bolus=`getopt1 "--bolus" $@`
IAF=`getopt1 "--iaf" $@`
IBF=`getopt1 "--ibf" $@`
SliceDT=`getopt1 "--slicedt" $@`
MotionCorrection=`getopt1 "--mc" $@`
RegionAnalysis=`getopt1 "--regionanalysis" $@`
CalibMethod=`getopt1 "--cmethod" $@`
TR=`getopt1 "--tr" $@`
Cgain=`getopt1 "--cgain" $@`
PartialVolumeCorrection=`getopt1 "--pvcmethod" $@`
LogFile=`getopt1 "--logfile" $@`

log_SetPath "${LogFile}"

log_Msg 3 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 3 "+                                                                        +"
log_Msg 3 "+                     START: CBF quantification                          +"
log_Msg 3 "+                                                                        +"
log_Msg 3 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 2 "Inputasl:$Inputasl"
log_Msg 2 "InputM0:$InputM0"
log_Msg 2 "OutDir:$OutDir"
log_Msg 2 "WD:$WD"
log_Msg 2 "T1:$T1"
log_Msg 2 "T1brain:$T1brain"
log_Msg 2 "SinChanT1Folder:$SinChanT1Folder"
log_Msg 2 "biasT1Folder:$biasT1Folder"
log_Msg 2 "T1w2StdWarp:$T1w2StdWarp"
log_Msg 2 "ASLType:$ASLType"
log_Msg 2 "PLDs:$PLDs"
log_Msg 2 "TIs:$TIs"
log_Msg 2 "Bolus:$Bolus"
log_Msg 2 "IAF:$IAF"
log_Msg 2 "IBF:$IBF"
log_Msg 2 "SliceDT:$SliceDT"
log_Msg 2 "MotionCorrection:$MotionCorrection"
log_Msg 2 "CalibMethod:$CalibMethod"
log_Msg 2 "TR:$TR"
log_Msg 2 "Cgain:$Cgain"
log_Msg 2 "PartialVolumeCorrection:$PartialVolumeCorrection"
log_Msg 2 "RegionAnalysis:$RegionAnalysis"
log_Msg 2 "LogFile:$LogFile"
log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

#=====================================================================================
###          Structural segmentation in the format expected by oxford_asl
#=====================================================================================

# oxford_asl --fastsrc expects <stub>_pve_0 (CSF), <stub>_pve_1 (GM), <stub>_pve_2 (WM) and <stub>_bias.
# Always use the single channel segmentation: in the multi channel output the GM/WM order differs.
FastSrcFolder=${WD}/struc_seg
FastSrc=${FastSrcFolder}/T1
if [ -e ${FastSrcFolder} ] ; then rm -r ${FastSrcFolder}; fi
mkdir -p ${FastSrcFolder}

log_Msg 3 "Preparing structural segmentation for oxford_asl"
$FSLDIR/bin/imcp ${SinChanT1Folder}/T1_pve_CSF ${FastSrc}_pve_0
$FSLDIR/bin/imcp ${SinChanT1Folder}/T1_pve_GM  ${FastSrc}_pve_1
$FSLDIR/bin/imcp ${SinChanT1Folder}/T1_pve_WM  ${FastSrc}_pve_2

# The structural images passed to oxford_asl are already bias corrected, so the bias field is not
# applied to them. It is only used by oxford_asl for sensitivity correction (--senscorr), which is
# not enabled, but oxford_asl always tries to read it, so provide a unity field.
$FSLDIR/bin/fslmaths ${T1brain} -mul 0 -add 1 ${FastSrc}_bias

#=====================================================================================
###                                  oxford_asl
#=====================================================================================

OxaslOpts="-i ${Inputasl} -c ${InputM0} -o ${OutDir}"
OxaslOpts="${OxaslOpts} --iaf=${IAF} --ibf=${IBF}"

if [ $ASLType = "PCASL" ] ; then
    OxaslOpts="${OxaslOpts} --casl"
fi

if [ ! X${PLDs} = X ] ; then
    OxaslOpts="${OxaslOpts} --plds=${PLDs}"
else
    OxaslOpts="${OxaslOpts} --tis=${TIs}"
fi

if [ ! X${Bolus} = X ] ; then
    OxaslOpts="${OxaslOpts} --bolus=${Bolus}"
fi

if [ ! X${SliceDT} = X ] ; then
    OxaslOpts="${OxaslOpts} --slicedt=${SliceDT}"
fi

if [ $MotionCorrection = "YES" ] ; then
    OxaslOpts="${OxaslOpts} --mc"
fi

OxaslOpts="${OxaslOpts} --tr=${TR} --cgain=${Cgain} --cmethod=${CalibMethod}"

# Structural data: oxford_asl performs ASL->T1 registration (initial + BBR) and outputs in standard space.
# NB: --warp must be given in the --warp=<file> form (the space separated form is mis-parsed by oxford_asl).
OxaslOpts="${OxaslOpts} -s ${T1} --sbrain=${T1brain} --fastsrc=${FastSrc}"
OxaslOpts="${OxaslOpts} --warp=${T1w2StdWarp} -S ${FSLDIR}/data/standard/MNI152_T1_2mm"

if [ $PartialVolumeCorrection = "BASIL" ] ; then
    OxaslOpts="${OxaslOpts} --pvcorr"
fi

# Region analysis: CBF/arrival statistics in GM/WM and Harvard-Oxford atlas ROIs (native_space/region_analysis/*.csv).
# oxford_asl uses the struc->std warp (--warp) to bring the atlases into ASL space.
if [ "$RegionAnalysis" = "YES" ] ; then
    OxaslOpts="${OxaslOpts} --region-analysis"
fi

log_Msg 3 "Running: oxford_asl ${OxaslOpts}"

# Keep oxford_asl's temporary files inside the subject folder rather than /tmp
OxaslTmp=${WD}/oxford_asl_tmp
if [ -e ${OxaslTmp} ] ; then rm -r ${OxaslTmp}; fi
mkdir -p ${OxaslTmp}

OxaslLog="$(dirname "${LogFile}")/oxford_asl.log"
log_Msg 3 "oxford_asl console output: ${OxaslLog}"
TMPDIR=${OxaslTmp} $FSLDIR/bin/oxford_asl ${OxaslOpts} > ${OxaslLog} 2>&1

# oxford_asl does not always return a non-zero exit code on failure, so check the main output exists
if [ `$FSLDIR/bin/imtest ${OutDir}/native_space/perfusion_calib` = 0 ] ; then
    log_Msg 3 "ERROR: oxford_asl did not produce ${OutDir}/native_space/perfusion_calib. See ${OxaslLog}"
    exit 1
fi
if [ ! -f ${OutDir}/native_space/asl2struct.mat ] ; then
    log_Msg 3 "ERROR: oxford_asl did not produce the ASL to structural transformation ${OutDir}/native_space/asl2struct.mat"
    exit 1
fi
# A failed region analysis only affects the ASL IDPs (they will be NaN), so warn rather than stop
if [ "$RegionAnalysis" = "YES" ] && [ ! -f ${OutDir}/native_space/region_analysis/region_analysis.csv ] ; then
    log_Msg 3 "WARNING: oxford_asl region analysis did not produce ${OutDir}/native_space/region_analysis/region_analysis.csv. See ${OxaslLog}"
fi

rm -rf ${OxaslTmp} ${FastSrcFolder}

log_Msg 3 ""
log_Msg 3 "                       END: CBF quantification"
log_Msg 3 "                    END: `date`"
log_Msg 3 "=========================================================================="
log_Msg 3 "                             ===============                              "
