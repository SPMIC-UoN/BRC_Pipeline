#!/bin/bash
# Last update: 26/11/2026

# Authors: Stefan Pszczolkowski, Ali-Reza Mohammadi-Nejad, & Stamatios N Sotiropoulos
#
# Copyright 2018 University of Nottingham

set -e

# --------------------------------------------------------------------------------
#  Usage Description Function
# --------------------------------------------------------------------------------

Usage()
{
  echo " "
  echo " "
  echo "`basename $0`: Process arterial spin labelling (ASL) data using oxford_asl"
  echo " "
  echo "Usage: `basename $0`"
  echo "Compulsory arguments (You MUST set one or more of):"
  echo " --input <path>                       full path of the filename of the ASL data (label/control pairs or difference images, see --iaf)"
  echo " --input_m0 <path>                    full path of the filename of calibration (M0) image"
  echo " --path <path>                        output directory"
  echo " --subject <subject name>             output directory is a subject name folder in input image directory"
  echo " "
  echo "Acquisition options:"
  echo " --asltype <type>                     Labelling scheme. Values: PCASL (default) or PASL"
  echo " --plds <list>                        Comma separated list of post-labelling delays in seconds (pCASL), e.g. 0.25,0.5,0.75,1,1.25,1.5"
  echo " --tis <list>                         Comma separated list of inversion times in seconds (pASL, or pCASL as PLD+bolus)"
  echo "                                      Exactly one of --plds or --tis should be given. If neither is given for pCASL data the"
  echo "                                      legacy default (--tis 3, i.e. PLD 2s with 1s bolus) is used"
  echo " --bolus <value/list>                 Bolus (labelling) duration in seconds, single value or one per PLD (default 1)"
  echo " --iaf <format>                       Input ASL format. Values: diff (default, already subtracted), tc (label then control),"
  echo "                                      ct (control then label)"
  echo " --ibf <format>                       Input block format for multi-PLD/TI data. Values: rpt (default, blocks of repeats, i.e."
  echo "                                      all PLDs for repeat 1, then all PLDs for repeat 2...) or tis (all repeats of PLD 1, then PLD 2...)"
  echo " --slicedt <value>                    Time difference between acquisition of successive slices in seconds, for 2D multi-slice"
  echo "                                      readouts (default 0, i.e. 3D readout or no slice timing correction)"
  echo " "
  echo "Processing options:"
  echo " --mc                                 Apply motion correction (mcflirt) to the ASL data"
  echo " --cmethod <method>                   Calibration method. Values: voxel (default, voxelwise M0) or single (single M0 from CSF reference)"
  echo " --tr <value>                         Repetition time (TR) of calibration data in seconds (default 3.2)"
  echo " --cgain <value>                      Relative gain between calibration and ASL image (default 1)"
  echo " --pvcmethod <method>                 Partial volume correction method on quantified CBF map"
  echo "                                      Values: NONE (default), BASIL (spatial PVC within oxford_asl) or MLTS (Liang et al. 2012)"
  echo " --noregion                           Do not run the oxford_asl region analysis (mean CBF/arrival in GM/WM and Harvard-Oxford"
  echo "                                      atlas ROIs, needed for the ASL IDPs). Default: region analysis is run"
  echo " --name <folder name>                 Output folder name of the perfusion analysis pipeline. Default: aslMRI"
  echo "                                      NB: IDPs (idp_extract.sh) are only extracted from the default folder (aslMRI)"
  echo " --help                               help"
  echo " "
  echo "Deprecated (still accepted):"
  echo " --input_pwi <path>                   same as --input (difference image)"
  echo " --ti <value>                         same as --tis"
  echo " "
  echo " "
}

# Just give usage if no arguments specified
if [ $# -eq 0 ] ; then Usage; exit 0; fi

################################################## OPTION PARSING #####################################################

log=`echo "$@"`

# default values
TR="3.2"
TIs=""
PLDs=""
Bolus=""
Cgain="1"
ASLType="PCASL"
IAF="diff"
IBF="rpt"
SliceDT=""
MotionCorrection="NO"
CalibMethod="voxel"
PartialVolumeCorrection="NONE"
RegionAnalysis="YES"
OutFolderName="aslMRI"
superlevel="4"
PathOfaslMRI=
PathOfM0aslMRI=

while [ "$1" != "" ]; do
    case $1 in
      --path )                shift
                              Path=$1
                              ;;

      --subject )             shift
                              Subject=$1
                              ;;

      --input | --input_pwi ) shift
                              PathOfaslMRI=$1
                              ;;

      --input_m0 )            shift
                              PathOfM0aslMRI=$1
                              ;;

      --asltype )             shift
                              ASLType="$(echo $1 | tr '[:lower:]' '[:upper:]')"
                              ;;

      --plds )                shift
                              PLDs=$1
                              ;;

      --tis | --ti )          shift
                              TIs=$1
                              ;;

      --bolus )               shift
                              Bolus=$1
                              ;;

      --iaf )                 shift
                              IAF="$(echo $1 | tr '[:upper:]' '[:lower:]')"
                              ;;

      --ibf )                 shift
                              IBF="$(echo $1 | tr '[:upper:]' '[:lower:]')"
                              ;;

      --slicedt )             shift
                              SliceDT=$1
                              ;;

      --mc )                  MotionCorrection="YES"
                              ;;

      --noregion )            RegionAnalysis="NO"
                              ;;

      --cmethod )             shift
                              CalibMethod="$(echo $1 | tr '[:upper:]' '[:lower:]')"
                              ;;

      --tr )                  shift
                              TR=$1
                              ;;

      --cgain )               shift
                              Cgain=$1
                              ;;

      --pvcmethod )           shift
                              # Convert to all UPPERCASE (to allow NONE, None, none, MLTS, mLTS, basil, etc.)
                              PartialVolumeCorrection="$(echo $1 | tr '[:lower:]' '[:upper:]')"
                              ;;

      --name )                shift
                              OutFolderName=$1
                              ;;

      --help )                Usage
                              exit
                              ;;

      * )                     echo "Unrecognised option: $1"
                              Usage
                              exit 1

    esac
    shift
done

#=====================================================================================
###                          Sanity checking of arguments
#=====================================================================================

if [ X$Path = X ] || [ X$Subject = X ] || [ X$PathOfaslMRI = X ] || [ X$PathOfM0aslMRI = X ] ; then
    echo ""
    echo "All of the compulsory arguments --path, --subject, --input and --input_m0 MUST be used"
    echo ""
    exit 1;
fi

for f in "${PathOfaslMRI}" "${PathOfM0aslMRI}" ; do
    if [ `$FSLDIR/bin/imtest "$f"` = 0 ] ; then
        echo ""
        echo "Input image not found: $f"
        echo ""
        exit 1;
    fi
done

case $ASLType in
    PCASL | CASL ) ASLType="PCASL" ;;
    PASL )         ;;
    * )            echo ""; echo "Invalid ASL type: $ASLType. Valid values are PCASL and PASL"; echo ""; exit 1 ;;
esac

case $IAF in
    diff | tc | ct ) ;;
    * )              echo ""; echo "Invalid input ASL format (--iaf): $IAF. Valid values are diff, tc and ct"; echo ""; exit 1 ;;
esac

case $IBF in
    rpt | rpts ) IBF="rpt" ;;
    tis )        ;;
    * )          echo ""; echo "Invalid input block format (--ibf): $IBF. Valid values are rpt and tis"; echo ""; exit 1 ;;
esac

case $CalibMethod in
    voxel | single ) ;;
    * )              echo ""; echo "Invalid calibration method (--cmethod): $CalibMethod. Valid values are voxel and single"; echo ""; exit 1 ;;
esac

case $PartialVolumeCorrection in
    NONE | MLTS | BASIL ) ;;
    * )                   echo ""; echo "Invalid partial volume correction method: $PartialVolumeCorrection. Valid values are NONE, BASIL and MLTS"; echo ""; exit 1 ;;
esac

if [ ! X$SliceDT = X ] && ! [[ $SliceDT =~ ^[0-9]*\.?[0-9]+$ ]] ; then
    echo ""
    echo "Invalid slice timing difference (--slicedt): $SliceDT. Must be a non-negative number of seconds"
    echo ""
    exit 1;
fi

if [ ! X$PLDs = X ] && [ ! X$TIs = X ] ; then
    echo ""
    echo "Only one of --plds and --tis can be specified"
    echo ""
    exit 1;
fi

if [ $ASLType = "PASL" ] && [ ! X$PLDs = X ] ; then
    echo ""
    echo "For pASL data the timing must be given as inversion times (--tis), not PLDs"
    echo ""
    exit 1;
fi

if [ X$PLDs = X ] && [ X$TIs = X ] ; then
    if [ $ASLType = "PCASL" ] ; then
        # Preserve the behaviour of previous versions of the pipeline
        TIs="3"
        TimingWarning="No --plds or --tis given: using legacy default --tis 3 (PLD 2s with 1s bolus)"
    else
        echo ""
        echo "For pASL data the inversion times must be given with --tis"
        echo ""
        exit 1;
    fi
fi

if [ $ASLType = "PCASL" ] && [ X$Bolus = X ] ; then
    Bolus="1"
fi

if [ $MotionCorrection = "YES" ] ; then
    nvols=`$FSLDIR/bin/fslval "${PathOfaslMRI}" dim4`
    if [ "$nvols" -le 1 ] ; then
        echo ""
        echo "Motion correction (--mc) requires 4D ASL data but the input has a single volume"
        echo ""
        exit 1;
    fi
fi

#=====================================================================================
###                          Sanity checking of filetype
#=====================================================================================

if [ ! $FSLOUTPUTTYPE = "NIFTI" ] && [ ! $FSLOUTPUTTYPE = "NIFTI_GZ" ] ; then
    echo ""
    echo "This pipeline only works with Nifti files. Please set-up FSL's FSLOUTPUTTYPE environment varialbe to 'NIFTI' or 'NIfTI_GZ' before running (currently '$FSLOUTPUTTYPE')"
    echo ""
    exit 1;
fi

#=====================================================================================
###                                Naming Conventions
#=====================================================================================

AnalysisFolderName="analysis"
aslMRIFolderName=${OutFolderName}
rawFolderName="raw"
AnatMRIFolderName="anatMRI"
T1FolderName="T1"
segFolderName="seg"
TissueFolderName="tissue"
SingChanFolderName="sing_chan"
biasFolderName="bias"

logFolderName="log"
preprocessFolderName="preproc"
processedFolderName="processed"
tempFolderName="temp"
PVCFolderName="pvc"
regFolderName="reg"
dataFolderName="data"
data2stdFolderName="data2std"
oxaslFolderName="oxford_asl"

NameOfaslMRI="aslMRI"
OrigASLName="${NameOfaslMRI}_orig"
aslMRI2strOutputTransform="${NameOfaslMRI}2str.mat"
str2aslMRIOutputTransform="str2${NameOfaslMRI}.mat"
aslMRI2StandardTransform="${NameOfaslMRI}2std"
Standard2aslMRITransform="std2${NameOfaslMRI}"
log_Name="log.txt"

#=====================================================================================
###                                  Setup PATHS
#=====================================================================================

Path=${Path}/${Subject}

if [ ! -d "$Path" ]; then
    mkdir $Path;
fi

AnalysisFolder=${Path}/${AnalysisFolderName}
AnatMRIFolder=${AnalysisFolder}/${AnatMRIFolderName}
T1Folder=${AnatMRIFolder}/${T1FolderName}

if [ ! -e ${T1Folder} ] ; then
    echo ""
    echo "Perfusion preprocessing depends on the outputs generated by Structural preprocessing. So perfusion"
    echo "preprocessing should not be attempted on data sets for which structural preprocessing is not yet complete."
    echo ""
    exit 1;
fi

rawFolder=${Path}/${rawFolderName}
aslMRIrawFolder=${rawFolder}/${aslMRIFolderName}
aslMRIFolder=${AnalysisFolder}/${aslMRIFolderName}
logFolder=${aslMRIFolder}/${logFolderName}
preprocFolder=${aslMRIFolder}/${preprocessFolderName}
processedFolder=${aslMRIFolder}/${processedFolderName}
TempFolder=${aslMRIFolder}/${tempFolderName}
regFolder=${TempFolder}/${regFolderName}
PVCFolder=${TempFolder}/${PVCFolderName}
oxaslFolder=${TempFolder}/${oxaslFolderName}
preprocT1Folder=${T1Folder}/${preprocessFolderName}
processedT1Folder=${T1Folder}/${processedFolderName}
dataT1Folder=${processedT1Folder}/${dataFolderName}
segT1Folder=${processedT1Folder}/${segFolderName}
TissueT1Folder=${segT1Folder}/${TissueFolderName}
SinChanT1Folder=${TissueT1Folder}/${SingChanFolderName}
regT1Folder=${preprocT1Folder}/${regFolderName}
biasT1Folder=${preprocT1Folder}/${biasFolderName}

for f in ${dataT1Folder}/T1_unbiased ${dataT1Folder}/T1_unbiased_brain ${SinChanT1Folder}/T1_pve_CSF ${SinChanT1Folder}/T1_pve_GM ${SinChanT1Folder}/T1_pve_WM ${regT1Folder}/T1_2_std_warp_field ; do
    if [ `$FSLDIR/bin/imtest $f` = 0 ] ; then
        echo ""
        echo "Required structural pipeline output not found: $f"
        echo "Perfusion preprocessing needs the single-channel tissue segmentation and the non-linear T1 to standard registration."
        echo ""
        exit 1;
    fi
done

mkdir -p ${TempFolder}
mkdir -p ${aslMRIrawFolder}
if [ -e ${logFolder} ] ; then rm -r ${logFolder}; fi; mkdir ${logFolder}
if [ -e ${preprocFolder} ] ; then rm -r ${preprocFolder}; fi; mkdir ${preprocFolder}
if [ -e ${processedFolder} ] ; then rm -r ${processedFolder}; fi; mkdir ${processedFolder}
if [ -e ${regFolder} ] ; then rm -r ${regFolder}; fi; mkdir ${regFolder}
if [ -e ${PVCFolder} ] ; then rm -r ${PVCFolder}; fi; mkdir ${PVCFolder}
if [ -e ${oxaslFolder} ] ; then rm -r ${oxaslFolder}; fi

#=====================================================================================
###                              Setup the Log file
#=====================================================================================

${BRCDIR}/Show_version.sh \
      --showdiff="no" \
      --logfile=${logFolder}/${log_Name}
Start_Time="$(date -u +%s)"

source $BRC_GLOBAL_SCR/log.shlib  # Logging related functions
log_SetPath "${logFolder}/${log_Name}"

log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 2 "Original command:"
log_Msg 2 "$log"
log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 2 "Parsing Command Line Options"
log_Msg 2 "Path: $Path"
log_Msg 2 "Subject: $Subject"
log_Msg 2 "PathOfaslMRI: $PathOfaslMRI"
log_Msg 2 "PathOfM0aslMRI: $PathOfM0aslMRI"
log_Msg 2 "ASLType: $ASLType"
log_Msg 2 "PLDs: $PLDs"
log_Msg 2 "TIs: $TIs"
log_Msg 2 "Bolus: $Bolus"
log_Msg 2 "IAF: $IAF"
log_Msg 2 "IBF: $IBF"
log_Msg 2 "SliceDT: $SliceDT"
log_Msg 2 "MotionCorrection: $MotionCorrection"
log_Msg 2 "CalibMethod: $CalibMethod"
log_Msg 2 "TR: $TR"
log_Msg 2 "Cgain: $Cgain"
log_Msg 2 "PartialVolumeCorrection: $PartialVolumeCorrection"
log_Msg 2 "RegionAnalysis: $RegionAnalysis"
log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

if [ ! "X${TimingWarning}" = X ] ; then
    log_Msg 3 "WARNING: ${TimingWarning}"
fi

if [ ! "${OutFolderName}" = "aslMRI" ] ; then
    log_Msg 3 "WARNING: Non-default output folder name (--name ${OutFolderName}). IDPs (idp_extract.sh) are only extracted from analysis/aslMRI, so they will NOT be extracted for this run"
fi

#=====================================================================================
###                                   DO WORK
#=====================================================================================

log_Msg 3 "OutputDir is: ${aslMRIFolder}"

# Remove raw copy with the name used by previous versions of the pipeline
if [ `$FSLDIR/bin/imtest ${aslMRIrawFolder}/${OrigASLName}_PWI` = 1 ] ; then $FSLDIR/bin/imrm ${aslMRIrawFolder}/${OrigASLName}_PWI; fi
$FSLDIR/bin/imcp ${PathOfaslMRI} ${aslMRIrawFolder}/${OrigASLName}
$FSLDIR/bin/imcp ${PathOfM0aslMRI} ${aslMRIrawFolder}/${OrigASLName}_M0

Part1Args="--aslmrirawfolder=${aslMRIrawFolder} \
           --origaslname=${OrigASLName} \
           --nameofaslmri=${NameOfaslMRI} \
           --sinchanfolder=${SinChanT1Folder} \
           --biast1folder=${biasT1Folder} \
           --datat1folder=${dataT1Folder} \
           --regt1folder=${regT1Folder} \
           --pvcmethod=${PartialVolumeCorrection} \
           --owarp=${aslMRI2strOutputTransform} \
           --oinwarp=${str2aslMRIOutputTransform} \
           --outasl2stdtrans=${aslMRI2StandardTransform} \
           --outstd2asltrans=${Standard2aslMRITransform} \
           --oxaslfolder=${oxaslFolder} \
           --pvcfolder=${PVCFolder} \
           --regfolder=${regFolder} \
           --tempfolder=${TempFolder} \
           --preprocfolder=${preprocFolder} \
           --processedfolder=${processedFolder} \
           --asltype=${ASLType} \
           --plds=${PLDs} \
           --tis=${TIs} \
           --bolus=${Bolus} \
           --iaf=${IAF} \
           --ibf=${IBF} \
           --slicedt=${SliceDT} \
           --mc=${MotionCorrection} \
           --cmethod=${CalibMethod} \
           --tr=${TR} \
           --cgain=${Cgain} \
           --regionanalysis=${RegionAnalysis} \
           --superlevel=${superlevel} \
           --subject=${Subject} \
           --start=${Start_Time} \
           --logfile=${logFolder}/${log_Name}"

if [ $CLUSTER_MODE = "YES" ] ; then

    # BASIL partial volume correction and multi-PLD fitting can take considerably longer than single-PLD quantification
    jobID1=`${JOBSUBpath}/jobsub -q cpu -p 1 -s BRC_PMRI_${Subject} -t 04:00:00 -m 60 -c "${BRC_PMRI_SCR}/aslMRI_preproc_part_1.sh ${Part1Args}" &`
    jobID1=`echo -e $jobID1 | awk '{ print $NF }'`
    echo "jobID_1: ${jobID1}"

else

    ${BRC_PMRI_SCR}/aslMRI_preproc_part_1.sh ${Part1Args}

fi
